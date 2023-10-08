import HealthKit
import Observation
import SwiftUI

@MainActor
@Observable
final class HealthSync {
    enum Progress: Equatable {
        case preparing
        case reading(Metric, position: Int, total: Int)
        case sending(position: Int, total: Int)
    }

    enum Problem: Equatable {
        case macUnreachable
        case pairingRejected
        case health
        case pauseNotSaved
        case other(String)
    }

    enum Phase: Equatable {
        case ready, exporting(Progress), stopped, done, empty, problem(Problem)
    }

    private let storage = SyncStorage()
    private let keychain = ReceiverKeychain()
    @ObservationIgnored private lazy var source = HealthSource()
    private var observers: [HKObserverQuery] = []
    private var observedMetrics: Set<Metric> = []
    private var work: Task<Void, Never>?
    private var queued: (plan: ExportPlan, rescan: Bool)?
    private var needsRefresh = false
    var isForeground = false

    private(set) var loaded = false
    private(set) var loadFailed = false
    private(set) var missingState = false
    private(set) var receiver: Receiver?

    /// An export the owner started. A background refresh sets only `running`.
    private(set) var exporting = false
    private(set) var running = false
    /// What the current export reads and sends.
    private(set) var exportingPlan: ExportPlan?
    private(set) var progress = Progress.preparing
    private(set) var problem: Problem?
    private(set) var stopped = false

    /// The choice this pairing already works with.
    private(set) var exportedPlan: ExportPlan?
    private(set) var historyStart: Date?
    private(set) var pending = 0
    private(set) var lastAcknowledged: Date?
    private(set) var hasCompletedRead = false
    private(set) var recordCounts: [Metric: Int] = [:]
    private(set) var accessLimits: [Metric: Date] = [:]
    private(set) var sentInExport = 0

    var phase: Phase {
        if exporting { return .exporting(progress) }
        if let problem { return .problem(problem) }
        if stopped { return .stopped }
        guard exportedPlan != nil else { return .ready }
        if !hasCompletedRead || pending > 0 { return .stopped }
        return recordCounts.values.contains { $0 > 0 } ? .done : .empty
    }

    var limitedMetrics: [Metric] {
        guard let historyStart else { return [] }
        return Metric.allCases.filter { (accessLimits[$0] ?? historyStart) > historyStart }
    }

    // MARK: Pairing

    func load() async {
        guard !running else { return }
        #if OCTOPUS_UI_SMOKE
        if loadFixture() { return }
        #endif
        loaded = false
        missingState = false
        defer { loaded = true }
        do {
            receiver = try keychain.read()
            stopped = receiver?.exportPaused == true
            if let receiver, let state = try storage.restore(for: receiver) {
                show(state)
                await observe(state.metrics)
            }
            loadFailed = false
        } catch SyncError.missingState {
            loadFailed = true
            missingState = true
        } catch {
            loadFailed = true
        }
    }

    func pair(_ invitation: PairingInvitation) async throws {
        #if OCTOPUS_UI_SMOKE
        if fixture != nil { return try await pairFixture(invitation) }
        #endif
        var receiver = try await ReceiverPairing().pair(invitation)
        receiver.needsInitialState = true
        try keychain.save(receiver)
        clearReport()
        self.receiver = receiver
    }

    func disconnect() async {
        queued = nil
        // A HealthKit update can ask for another pass while the current one is stopping.
        while running {
            needsRefresh = false
            work?.cancel()
            await work?.value
        }
        do {
            if !isFixture {
                try keychain.forget()
                try storage.forget()
            }
            await source.stopObserving(observers)
            observers = []
            observedMetrics = []
            receiver = nil
            loadFailed = false
            missingState = false
            clearReport()
        } catch {
            problem = .other("Could not clear the saved connection. Unlock this iPhone and try again.")
        }
    }

    private func clearReport() {
        exportedPlan = nil
        historyStart = nil
        pending = 0
        lastAcknowledged = nil
        hasCompletedRead = false
        recordCounts = [:]
        accessLimits = [:]
        sentInExport = 0
        problem = nil
        stopped = false
    }

    // MARK: Export

    /// Starts an export. During an export, switches it to the new choice.
    func export(_ plan: ExportPlan, rescan: Bool = false) {
        guard plan.isReady, receiver != nil, !loadFailed else { return }
        queued = (plan, rescan)
        exporting = true
        problem = nil
        sentInExport = 0
        progress = .preparing
        if running { work?.cancel() } else { startNext() }
    }

    func stop() {
        guard (exporting || stopped), var receiver else { return }
        queued = nil
        needsRefresh = false
        stopped = true
        work?.cancel()
        receiver.exportPaused = true
        do {
            if !isFixture { try keychain.save(receiver) }
            self.receiver = receiver
            problem = nil
        } catch {
            problem = .pauseNotSaved
        }
    }

    /// Sends new records for the choice that was already exported.
    func refresh() async {
        #if !OCTOPUS_BACKGROUND_SYNC
        guard isForeground else { return }
        #endif
        // After Stop, only the owner continues the export.
        guard exportedPlan != nil, receiver != nil, !loadFailed, !stopped, !isFixture else { return }
        needsRefresh = true
        if !running { startNext() }
        await work?.value
    }

    private func startNext() {
        let next = queued
        guard next != nil || needsRefresh else { return }
        queued = nil
        if next == nil { needsRefresh = false }
        running = true
        exportingPlan = next?.plan
        work = Task { await run(next?.plan, rescan: next?.rescan ?? false) }
    }

    private func run(_ plan: ExportPlan?, rescan: Bool) async {
        do {
            try Task.checkCancellation()
            #if OCTOPUS_UI_SMOKE
            if let fixture, let plan {
                stopped = false
                try await simulate(plan, fixture)
            } else {
                try await synchronize(plan, rescan: rescan)
            }
            #else
            try await synchronize(plan, rescan: rescan)
            #endif
            try Task.checkCancellation()
            problem = nil
        } catch is CancellationError {
            // Stopped by the owner or replaced by a newer choice. Saved packets stay in the queue.
        } catch SyncError.missingState {
            loadFailed = true
            missingState = true
        } catch {
            if queued == nil && !Task.isCancelled { problem = Self.problem(for: error) }
        }
        running = false
        if queued == nil { exporting = false }
        startNext()
    }

    private static func problem(for error: any Error) -> Problem {
        switch error {
        case SyncError.rejected(401): return .pairingRejected
        case SyncError.rejected(408), SyncError.rejected(429), SyncError.rejected(500...599): return .macUnreachable
        case let failure as SyncError: return .other(failure.errorDescription ?? "The export stopped.")
        case let failure as PairingError:
            switch failure {
            case .timedOut, .unreachable, .connectionFailed: return .macUnreachable
            case .fingerprintMismatch, .certificateRejected: return .pairingRejected
            default: return .other(failure.errorDescription ?? "The export stopped.")
            }
        default: return .health
        }
    }

    private func synchronize(_ plan: ExportPlan?, rescan: Bool) async throws {
        guard let receiver else { return }
        guard plan != nil || receiver.exportPaused != true else { return }
        progress = .preparing
        var state: SyncState
        if let persisted = try storage.restore(for: receiver) {
            state = persisted
            if let plan {
                try await source.authorize(plan.metrics)
                try Task.checkCancellation()
                state.adopt(metrics: plan.metrics, depth: plan.depth,
                            start: plan.start(calendar: state.calendar, earliest: source.earliestPermittedDate()))
                if rescan { state.anchors.removeAll() }
                state.blockedStatus = nil
                try await save(state)
            }
        } else {
            guard let plan else { return }
            try await source.authorize(plan.metrics)
            try Task.checkCancellation()
            state = SyncState(stream: receiver.stream, now: .now, metrics: plan.metrics, calendar: .current,
                              start: plan.start(earliest: source.earliestPermittedDate()), depth: plan.depth)
            try await save(state)
        }
        try Task.checkCancellation()
        if receiver.needsInitialState == true || receiver.exportPaused == true || stopped {
            // Persist the established marker before sending any packet. A crash between
            // the two writes still leaves the matching state available on next launch.
            var established = receiver
            established.needsInitialState = false
            established.exportPaused = nil
            try keychain.save(established)
            self.receiver = established
            stopped = false
        }
        show(state)
        await observe(state.metrics)
        if let blocked = state.blockedStatus { throw SyncError.rejected(blocked) }
        try await drain(&state, receiver: receiver)
        try await capture(&state)
        try await drain(&state, receiver: receiver)
    }

    /// The saved state holds the whole history, so encoding it stays off the main actor.
    private func save(_ state: SyncState) async throws {
        let storage = storage
        try await Task.detached(priority: .userInitiated) { try storage.save(state) }.value
    }

    private func show(_ state: SyncState) {
        exportedPlan = ExportPlan(metrics: state.metrics, depth: state.scope, date: state.start)
        historyStart = state.start
        pending = state.outbox.count
        lastAcknowledged = state.lastAcknowledged
        hasCompletedRead = state.hasCompletedRead == true
        recordCounts = state.records.filter { state.metrics.contains($0.key) }.mapValues(\.count)
        accessLimits = state.limits
    }

    private func observe(_ metrics: Set<Metric>) async {
        guard metrics != observedMetrics else { return }
        observedMetrics = metrics
        await source.stopObserving(observers)
        observers = await source.observe(metrics) { [weak self] in
            await self?.refresh()
        }
    }

    private func capture(_ state: inout SyncState) async throws {
        let total = state.metrics.count
        var position = 1
        progress = .reading(state.metrics.contains(.sleepAnalysis) ? .sleepAnalysis : .bodyMass,
                            position: position, total: total)
        let limits = try await source.limits(state.metrics)
        state.updateLimits(limits)
        accessLimits = limits
        source.sourceAliases = state.aliases
        var deltas: [Metric: HealthDelta] = [:]
        if state.metrics.contains(.sleepAnalysis) {
            let (delta, nextAnchor) = try await source.changes(.sleepAnalysis, since: state.start,
                                                               anchor: state.anchors[.sleepAnalysis]) { _, _, _ in true }
            deltas[.sleepAnalysis] = delta
            state.anchors[.sleepAnalysis] = nextAnchor
            position += 1
        }
        let planner = SyncPlanning(before: state, sleep: deltas[.sleepAnalysis] ?? .init())
        let (previous, updated) = await Task.detached(priority: .userInitiated) {
            (planner.previousNights, planner.updatedNights)
        }.value
        let affected = Set(previous).symmetricDifference(updated).sorted { $0.lowerBound < $1.lowerBound }
        let windows = NightWindows(updated)

        for metric in Metric.allCases where metric != .sleepAnalysis && state.metrics.contains(metric) {
            progress = .reading(metric, position: position, total: total)
            let known = state.records[metric] ?? [:]
            let (fetched, nextAnchor) = try await source.changes(metric, since: state.start, anchor: state.anchors[metric]) {
                start, end, id in
                !metric.isVital || known[id] != nil || windows.contains(start: start, end: end)
            }
            var delta = fetched
            if metric.isVital, state.anchors[metric] != nil {
                // A sleep correction can change eligibility without changing the vital's HealthKit anchor.
                for window in affected where window.upperBound > state.start {
                    let range = max(window.lowerBound, state.start)..<window.upperBound
                    let records = try await source.samples(metric, in: range)
                    for sample in records where delta.added[sample.id] == nil {
                        delta.added[sample.id] = sample
                    }
                }
            }
            deltas[metric] = delta
            state.anchors[metric] = nextAnchor
            position += 1
        }
        try Task.checkCancellation()
        state.aliases = source.sourceAliases
        state.hasCompletedRead = true
        state = try await Task.detached(priority: .userInitiated) { [state, deltas] in
            var next = state
            try planner.apply(deltas, to: &next)
            return next
        }.value
        try await save(state)
        show(state)
    }

    private func drain(_ state: inout SyncState, receiver: Receiver) async throws {
        let transport = BatchTransport(receiver: receiver)
        let total = state.outbox.count
        while let packet = state.outbox.first {
            progress = .sending(position: total - state.outbox.count + 1, total: total)
            try Task.checkCancellation()
            let receipt: Receipt
            do {
                receipt = try await transport.send(packet)
            } catch SyncError.rejected(let status) where (400...499).contains(status) && status != 408 && status != 429 {
                state.blockedStatus = status
                try await save(state)
                throw SyncError.rejected(status)
            } catch let failure as URLError {
                // A stopped request leaves the exact packet queued. The Mac answers a repeat with the same receipt.
                if failure.code == .cancelled { throw CancellationError() }
                throw PairingError(summarizing: failure)
            }
            sentInExport += try state.acknowledge(receipt)
            try await save(state)
            show(state)
        }
    }

    // MARK: Fixtures

    #if OCTOPUS_UI_SMOKE
    @ObservationIgnored var fixture: SmokeFixture?
    @ObservationIgnored private var rejectedInvitation = false
    private var isFixture: Bool { fixture != nil }

    private func loadFixture() -> Bool {
        guard let fixture else { return false }
        loaded = true
        loadFailed = fixture.saved != .readable
        missingState = fixture.saved == .missing
        guard fixture.paired else { return true }
        receiver = Self.fixtureReceiver
        if fixture.exported { showFixture(ExportPlan(), fixture) }
        return true
    }

    private static let fixtureReceiver = Receiver(origin: URL(string: "https://192.0.2.1:17844")!,
                                                  fingerprint: String(repeating: "9b26", count: 16),
                                                  stream: UUID(), token: "")

    private func pairFixture(_ invitation: PairingInvitation) async throws {
        try await Task.sleep(for: .milliseconds(400))
        if fixture?.rejectsFirstInvitation == true && !rejectedInvitation {
            rejectedInvitation = true
            throw PairingError.rejected(401)
        }
        clearReport()
        receiver = Self.fixtureReceiver
    }

    private func showFixture(_ plan: ExportPlan, _ fixture: SmokeFixture) {
        let counts: [Metric: Int] = [.bodyMass: 58, .sleepAnalysis: 612, .heartRate: 2_304]
        exportedPlan = plan
        historyStart = plan.start()
        hasCompletedRead = true
        recordCounts = fixture.outcome == .empty ? [:]
            : Dictionary(uniqueKeysWithValues: plan.metrics.map { ($0, counts[$0] ?? 96) })
        accessLimits = fixture.outcome == .limited && plan.metrics.contains(.heartRate)
            ? [.heartRate: plan.start().addingTimeInterval(86_400)] : [:]
        lastAcknowledged = fixture.outcome == .empty ? nil : .now
        pending = 0
    }

    private func simulate(_ plan: ExportPlan, _ fixture: SmokeFixture) async throws {
        let metrics = Metric.allCases.filter(plan.metrics.contains)
        for (index, metric) in metrics.enumerated() {
            progress = .reading(metric, position: index + 1, total: metrics.count)
            try await Task.sleep(for: fixture.pace)
        }
        exportedPlan = plan
        historyStart = plan.start()
        if fixture.outcome == .waiting && !fixtureRecovered {
            fixtureRecovered = true
            pending = 2
            throw PairingError.unreachable
        }
        if fixture.outcome == .rejected { throw SyncError.rejected(401) }
        if fixture.outcome == .failure { throw HistoryReadError.unavailable }
        if fixture.outcome != .empty {
            for packet in 1...4 {
                progress = .sending(position: packet, total: 4)
                try await Task.sleep(for: fixture.pace)
            }
        }
        showFixture(plan, fixture)
        sentInExport = recordCounts.values.reduce(0, +)
    }

    @ObservationIgnored private var fixtureRecovered = false
    #else
    private var isFixture: Bool { false }
    #endif
}
