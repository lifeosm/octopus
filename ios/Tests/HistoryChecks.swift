import Foundation

@MainActor
final class QueryCounts {
    var lookups = 0
    var windows = 0
}

@MainActor
struct SyntheticSource: HistorySource {
    let sleep: [Sample]
    let heart: [Sample]
    let limit: Date
    var failSleep = false
    var weights: [Sample] = []
    var weightLimit: Date?
    var queries = QueryCounts()

    func authorize(_ metrics: Set<Metric>) async throws {}

    func limits(_ metrics: Set<Metric>) async throws -> [Metric: Date] {
        var result: [Metric: Date] = [.heartRate: limit]
        result[.bodyMass] = weightLimit
        return result.filter { metrics.contains($0.key) }
    }

    func earliestSample(_ metric: Metric, from start: Date, until end: Date) async throws -> Date? {
        queries.lookups += 1
        return try records(metric, in: start..<end).map(\.start).min()
    }

    func samples(_ metric: Metric, in range: Range<Date>) async throws -> [Sample] {
        queries.windows += 1
        return try records(metric, in: range)
    }

    private func records(_ metric: Metric, in range: Range<Date>) throws -> [Sample] {
        switch metric {
        case .sleepAnalysis:
            if failSleep { throw CocoaError(.fileReadUnknown) }
            return sleep.filter { $0.overlaps(range) }
        case .heartRate: return heart.filter { $0.overlaps(range) }
        case .bodyMass:
            return weights.filter { record in
                record.overlaps(range) && (weightLimit.map { record.end >= $0 } ?? true)
            }
        default: return []
        }
    }
}

@main
struct HistoryChecks {
    @MainActor
    static func main() async {
        let format = ISO8601DateFormatter()
        func date(_ text: String) -> Date { format.date(from: text)! }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let start = date("2026-10-31T23:50:00+03:00")
        let midnight = start.addingTimeInterval(10 * 60)
        let end = start.addingTimeInterval(40 * 60)
        let zone = TimeZone(identifier: "Europe/Moscow")!
        func sleep(_ from: Date, _ to: Date, _ stage: Stage, source: String = "watch") -> Sample {
            Sample(id: UUID(), start: from, end: to, source: source, timeZone: zone, stage: stage)
        }
        var aliases = SourceAliases()
        let firstDevice = SourceAliases.Device(localIdentifier: "first", manufacturer: nil, model: "Watch", hardwareVersion: nil)
        let secondDevice = SourceAliases.Device(localIdentifier: "second", manufacturer: nil, model: "Watch", hardwareVersion: nil)
        let firstAlias = aliases.alias(bundle: "same.bundle", product: "Watch", device: firstDevice)
        let secondAlias = aliases.alias(bundle: "same.bundle", product: "Watch", device: secondDevice)
        precondition(firstAlias != secondAlias)
        precondition(aliases.alias(bundle: "same.bundle", product: "Watch", device: firstDevice) == firstAlias)
        precondition(aliases.alias(bundle: "same.bundle", product: "Watch", device: nil) != firstAlias)
        let sleepRecords = [
            sleep(start, end, .inBed, source: firstAlias),
            sleep(start, start.addingTimeInterval(20 * 60), .core, source: firstAlias),
            sleep(midnight, start.addingTimeInterval(30 * 60), .rem, source: firstAlias),
            sleep(start.addingTimeInterval(30 * 60), end, .awake, source: firstAlias),
            sleep(start, start.addingTimeInterval(25 * 60), .unspecified, source: secondAlias)
        ]
        let nights = Night.episodes(from: sleepRecords, calendar: calendar)
        precondition(nights.count == 1)
        let night = nights[0]
        precondition(night.wakeDay.month == 11 && night.wakeDay.day == 1)
        precondition(night.asleep == 30 * 60)
        precondition(night.stages.count == 4)
        precondition(night.stages.contains(where: { $0.stage == .inBed }))
        precondition(night.stages.allSatisfy { $0.source == firstAlias })

        func point(_ at: Date) -> Sample {
            Sample(id: UUID(), start: at, end: at, source: "watch", value: 62)
        }
        let crossing = Sample(id: UUID(), start: end.addingTimeInterval(-10),
                              end: end.addingTimeInterval(10), source: "watch", value: 62)
        precondition(Metric.oxygenSaturation.displayValue(0.97) == 97)
        precondition(Metric.heartRate.displayValue(62) == 62)
        var unknownZone = sleepRecords[1]
        unknownZone.timeZone = nil
        precondition(Night.episodes(from: [unknownZone], calendar: calendar).first?.wakeTimeZone == nil)
        precondition(point(start).overlaps(night.range))
        precondition(!point(end).overlaps(night.range))
        precondition(crossing.overlaps(night.range))

        calendar.timeZone = zone
        let now = date("2026-12-26T12:00:00+03:00")
        let windows = Coverage.windows(endingAt: now, calendar: calendar)
        precondition(windows.count == 25)
        precondition(windows.first?.lowerBound == date("2024-12-26T12:00:00+03:00"))
        precondition(windows.last?.upperBound == now)
        for (first, second) in zip(windows, windows.dropFirst()) {
            precondition(first.upperBound == second.lowerBound)
        }

        let scan = HistoryScan()
        let source = SyntheticSource(sleep: sleepRecords, heart: [point(start), point(end), crossing], limit: start)
        await scan.run([.bodyMass, .sleepAnalysis, .heartRate], source: source, now: now, calendar: calendar)
        guard case let .coverage(sleepCoverage) = scan.outcomes[.sleepAnalysis],
              case let .coverage(heartCoverage) = scan.outcomes[.heartRate],
              case let .coverage(weightCoverage) = scan.outcomes[.bodyMass] else {
            fatalError("Expected coverage for all three metrics")
        }
        precondition(scan.completed == scan.total && scan.total == 75)
        precondition(sleepCoverage.count == 5 && sleepCoverage.nightCount == 1)
        precondition(sleepCoverage.months.filter { $0.count > 0 }.count == 2)
        precondition(heartCoverage.count == 2 && heartCoverage.limitedFrom == start)
        precondition(weightCoverage.count == 0 && weightCoverage.first == nil)

        let boundarySample = Sample(id: UUID(), start: midnight.addingTimeInterval(-60),
                                    end: midnight, source: firstAlias, value: 62)
        let boundary = SyntheticSource(sleep: sleepRecords, heart: [boundarySample], limit: midnight)
        await scan.run([.sleepAnalysis, .heartRate], source: boundary, now: now, calendar: calendar)
        guard case let .coverage(boundaryCoverage) = scan.outcomes[.heartRate] else {
            fatalError("Expected coverage at the history cutoff")
        }
        precondition(boundaryCoverage.count == 1 && boundaryCoverage.limitedFrom == midnight)

        var failing = source
        failing.failSleep = true
        await scan.run([.sleepAnalysis, .heartRate], source: failing, now: now, calendar: calendar)
        guard case .failed = scan.outcomes[.sleepAnalysis], case .failed = scan.outcomes[.heartRate] else {
            fatalError("A failed sleep query must be distinguishable from empty sleep and vital history")
        }
        await checkHistoryPeriods(now: now, calendar: calendar)
        try! checkSync(now: now, calendar: calendar)
        try! checkLegacyScope(now: now, calendar: calendar)
        try! checkPlanChanges(now: now, calendar: calendar)
        checkPlanSelection(now: now, calendar: calendar)
        try! checkEstablishedPairingRecovery(now: now, calendar: calendar)
        try! checkPermissionDirection(now: now, calendar: calendar)
        try! checkWireSleepAdmission(now: now, calendar: calendar)
        checkPairingDiagnostics()
        print("History and sync checks passed")
    }

    @MainActor
    static func checkHistoryPeriods(now: Date, calendar: Calendar) async {
        let cutoff = calendar.date(byAdding: .day, value: -30, to: now)!
        let earliest = calendar.date(byAdding: .year, value: -10, to: now)!
        let date = calendar.date(byAdding: .month, value: -3, to: now)!
        let dayStart = calendar.startOfDay(for: date)
        precondition(HistoryDepth.month.lowerBound(now: now, calendar: calendar, customDate: date, earliest: earliest) == cutoff)
        precondition(HistoryDepth.year.lowerBound(now: now, calendar: calendar, customDate: date, earliest: earliest)
                     == calendar.date(byAdding: .year, value: -1, to: now))
        precondition(HistoryDepth.custom.lowerBound(now: now, calendar: calendar, customDate: date, earliest: earliest) == dayStart)
        precondition(HistoryDepth.all.lowerBound(now: now, calendar: calendar, customDate: date, earliest: earliest) == earliest)

        let old = Sample(id: UUID(), start: earliest, end: earliest, source: "fixture", value: 70)
        let edge = Sample(id: UUID(), start: dayStart, end: dayStart, source: "fixture", value: 71)
        let new = Sample(id: UUID(), start: cutoff, end: cutoff, source: "fixture", value: 72)
        var source = SyntheticSource(sleep: [], heart: [], limit: cutoff)
        source.weights = [old, edge, new]
        let scan = HistoryScan()
        await scan.run([.bodyMass], source: source, depth: .custom, customDate: date, now: now, calendar: calendar)
        guard case let .coverage(custom) = scan.outcomes[.bodyMass] else { fatalError("Expected custom coverage") }
        precondition(custom.first == dayStart && custom.count == 2)

        source.weightLimit = cutoff
        await scan.run([.bodyMass], source: source, depth: .year, now: now, calendar: calendar)
        guard case let .coverage(restricted) = scan.outcomes[.bodyMass] else { fatalError("Expected restricted coverage") }
        precondition(restricted.count == 1 && restricted.first == cutoff && restricted.limitedFrom == cutoff)

        source.weightLimit = nil
        await scan.run([.bodyMass], source: source, depth: .all, now: now, calendar: calendar)
        guard case let .coverage(all) = scan.outcomes[.bodyMass] else { fatalError("Expected all-history coverage") }
        precondition(all.count == 3 && all.first == earliest && all.months.first?.range.lowerBound == earliest)

        source.weights = [new]
        source.queries = QueryCounts()
        await scan.run([.bodyMass], source: source, depth: .all, now: now, calendar: calendar)
        precondition(source.queries.lookups == 1 && source.queries.windows <= 2)
        source.weights = []
        source.queries = QueryCounts()
        await scan.run([.bodyMass], source: source, depth: .all, now: now, calendar: calendar)
        precondition(source.queries.lookups == 1 && source.queries.windows == 0)
        guard case let .coverage(empty) = scan.outcomes[.bodyMass] else { fatalError("Expected empty coverage") }
        precondition(empty.count == 0)
    }

    static func checkPairingDiagnostics() {
        let invitation = "synthetic-invitation"
        let url = "https://192.0.2.1:4443/private"
        let details: [String: Any] = [
            NSURLErrorFailingURLErrorKey: URL(string: url)!,
            NSLocalizedDescriptionKey: invitation
        ]
        let cases: [(URLError.Code, PairingError)] = [
            (.timedOut, .timedOut),
            (.notConnectedToInternet, .unreachable),
            (.cannotConnectToHost, .unreachable),
            (.secureConnectionFailed, .secureConnectionFailed),
            (.serverCertificateUntrusted, .certificateRejected),
            (.unknown, .connectionFailed)
        ]
        for (code, expected) in cases {
            let summary = PairingError(summarizing: URLError(code, userInfo: details))
            precondition(summary == expected)
            precondition(summary.errorDescription?.contains(url) == false)
            precondition(summary.errorDescription?.contains(invitation) == false)
        }
        precondition(PairingError.unreachable.errorDescription?.contains("Local Network") == true)
        precondition(PairingError.unreachable.errorDescription?.contains("denied") == false)
        precondition(PairingError(summarizing: PairingError.fingerprintMismatch) == .fingerprintMismatch)
        precondition(PairingError.fingerprintMismatch.errorDescription != PairingError.certificateRejected.errorDescription)
        precondition(PairingError.rejected(401).errorDescription?.contains("Create a new QR code") == true)
        precondition(PairingError.rejected(400).errorDescription?.contains("HTTP 400") == true)
    }

    static func checkLegacyScope(now: Date, calendar: Calendar) throws {
        struct LegacyState: Encodable {
            let stream: UUID
            let start: Date
            let importedThrough: Date
            let calendar: Calendar
            let metrics: Set<Metric>
            let aliases = SourceAliases()
            let anchors: [Metric: Data]
            let limits: [Metric: Date]
            let records: [Metric: [UUID: Sample]]
            let nextSequence: Int
            let outbox: [PendingBatch]
            let lastAcknowledged: Date
            let blockedStatus: Int? = nil
        }

        let stream = UUID()
        let start = calendar.date(byAdding: .year, value: -2, to: now)!
        let earlier = calendar.date(byAdding: .year, value: -4, to: now)!
        let oldRecord = Sample(id: UUID(), start: start, end: start, source: "fixture", value: 70)
        let earlierRecord = Sample(id: UUID(), start: earlier, end: earlier, source: "fixture", value: 72)
        let batch = Batch(version: 0, stream: stream, seq: 8, batch: UUID(), changes: [WireChange.put(.bodyMass, oldRecord)!])
        let pending = PendingBatch(seq: batch.seq, id: batch.batch, bytes: try batch.encoded())
        let legacy = LegacyState(stream: stream, start: start, importedThrough: now, calendar: calendar,
                                 metrics: [.bodyMass], anchors: [.bodyMass: Data([1])],
                                 limits: [.bodyMass: start], records: [.bodyMass: [oldRecord.id: oldRecord]],
                                 nextSequence: 9, outbox: [pending], lastAcknowledged: now)
        var decoded = try JSONDecoder().decode(SyncState.self, from: JSONEncoder().encode(legacy))
        precondition(decoded.start == start && decoded.anchors == legacy.anchors)
        precondition(decoded.allAvailableHistory == nil)
        precondition(decoded.acknowledgedChanges == nil && decoded.hasCompletedRead == nil)
        precondition(decoded.scope == .custom)
        decoded.adopt(metrics: [.bodyMass], depth: .custom, start: start)
        precondition(decoded.start == start && decoded.anchors == legacy.anchors)
        decoded.adopt(metrics: [.bodyMass], depth: .custom, start: earlier)
        precondition(decoded.stream == stream && decoded.start == earlier && decoded.importedThrough == now)
        precondition(decoded.anchors.isEmpty && decoded.records == legacy.records)
        precondition(decoded.outbox == [pending] && decoded.nextSequence == 9)

        let path = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: path) }
        let storage = SyncStorage(directory: path)
        try storage.save(decoded)
        var reloaded = try storage.read(stream: stream)!
        precondition(reloaded.start == earlier && reloaded.outbox == [pending] && reloaded.anchors.isEmpty)
        let reconciliation = SyncPlanning(before: reloaded, sleep: .init())
        try reconciliation.apply([.bodyMass: .init(added: [oldRecord.id: oldRecord, earlierRecord.id: earlierRecord])],
                                 to: &reloaded)
        let earlierBatch = try JSONDecoder().decode(Batch.self, from: reloaded.outbox[1].bytes)
        precondition(reloaded.outbox.first == pending && earlierBatch.seq == 9)
        precondition(earlierBatch.changes == [WireChange.put(.bodyMass, earlierRecord)!])
        precondition(reloaded.records[.bodyMass]?.count == 2)
        try reloaded.acknowledge(Receipt(version: 0, stream: stream, seq: pending.seq, batch: pending.id, status: "committed"))
        precondition(reloaded.acknowledgedChanges == nil)
    }

    static func checkPlanChanges(now: Date, calendar: Calendar) throws {
        func start(_ depth: HistoryDepth, at moment: Date) -> Date {
            depth.lowerBound(now: moment, calendar: calendar, customDate: moment, earliest: .distantPast)
        }
        func weight(daysAgo: Double) -> Sample {
            let date = now.addingTimeInterval(-daysAgo * 86_400)
            return Sample(id: UUID(), start: date, end: date, source: "fixture", value: 72)
        }
        let recent = weight(daysAgo: 3)
        let older = weight(daysAgo: 200)
        var state = SyncState(stream: UUID(), now: now, metrics: [.bodyMass], calendar: calendar,
                              start: start(.month, at: now), depth: .month)
        state.records = [.bodyMass: [recent.id: recent]]
        state.anchors = [.bodyMass: Data([1])]
        state.hasCompletedRead = true
        try state.enqueue([WireChange.put(.bodyMass, recent)!])
        let queued = state.outbox

        // The same rolling period a week later continues from the saved position.
        let month = state.start
        state.adopt(metrics: [.bodyMass], depth: .month, start: start(.month, at: now.addingTimeInterval(7 * 86_400)))
        precondition(state.start == month && state.anchors == [.bodyMass: Data([1])] && state.hasCompletedRead == true)

        // A longer period reads again and sends only the records the Mac does not have.
        state.adopt(metrics: [.bodyMass], depth: .year, start: start(.year, at: now))
        precondition(state.start == start(.year, at: now) && state.anchors.isEmpty && state.hasCompletedRead == false)
        precondition(state.outbox == queued && state.nextSequence == 2)
        try SyncPlanning(before: state, sleep: .init())
            .apply([.bodyMass: .init(added: [recent.id: recent, older.id: older])], to: &state)
        let extended = try JSONDecoder().decode(Batch.self, from: state.outbox[1].bytes)
        precondition(extended.seq == 2 && extended.changes == [WireChange.put(.bodyMass, older)!])

        // A shorter period leaves the records on the Mac and queues no removals.
        state.anchors = [.bodyMass: Data([2])]
        state.adopt(metrics: [.bodyMass], depth: .month, start: start(.month, at: now))
        precondition(state.start == month && state.anchors.isEmpty)
        try SyncPlanning(before: state, sleep: .init())
            .apply([.bodyMass: .init(added: [recent.id: recent])], to: &state)
        precondition(state.outbox.count == 2 && state.records[.bodyMass]?.count == 2)

        // Metrics change within the same stream. Returning to a metric does not send it twice.
        let night = Sample(id: UUID(), start: now.addingTimeInterval(-7200), end: now.addingTimeInterval(-3600),
                           source: "fixture", stage: .core)
        let pulse = Sample(id: UUID(), start: now.addingTimeInterval(-5400), end: now.addingTimeInterval(-5400),
                           source: "fixture", value: 60)
        state.anchors = [.bodyMass: Data([3])]
        state.limits = [.bodyMass: month]
        state.adopt(metrics: [.sleepAnalysis, .heartRate], depth: .month, start: month)
        precondition(state.metrics == [.sleepAnalysis, .heartRate] && state.anchors.isEmpty && state.limits.isEmpty)
        precondition(state.records[.bodyMass]?.count == 2 && state.outbox.count == 2)
        let sleepDelta = HealthDelta(added: [night.id: night])
        try SyncPlanning(before: state, sleep: sleepDelta)
            .apply([.sleepAnalysis: sleepDelta, .heartRate: .init(added: [pulse.id: pulse])], to: &state)
        precondition(state.outbox.count == 3 && state.records[.heartRate]?.count == 1)
        state.adopt(metrics: [.sleepAnalysis, .heartRate, .bodyMass], depth: .month, start: month)
        try SyncPlanning(before: state, sleep: .init())
            .apply([.bodyMass: .init(added: [recent.id: recent])], to: &state)
        precondition(state.outbox.count == 3)

        // A metric with no visible records is read from the start after iOS grants access.
        state.anchors = [.sleepAnalysis: Data([4]), .respiratoryRate: Data([5])]
        state.adopt(metrics: [.sleepAnalysis, .respiratoryRate], depth: .month, start: month)
        precondition(state.anchors == [.sleepAnalysis: Data([4])])

        let saved = try JSONDecoder().decode(SyncState.self, from: JSONEncoder().encode(state))
        precondition(saved.scope == .month && saved.metrics == state.metrics && saved.start == month)
    }

    static func checkPlanSelection(now: Date, calendar: Calendar) {
        var plan = ExportPlan()
        precondition(plan.selectsAll && plan.isReady)
        plan.clear()
        precondition(plan.metrics.isEmpty && !plan.isReady)
        plan.set(.heartRate, selected: true)
        precondition(plan.metrics == [.heartRate, .sleepAnalysis])
        plan.set(.bodyMass, selected: true)
        plan.set(.sleepAnalysis, selected: false)
        precondition(plan.metrics == [.bodyMass])
        plan.selectAll()
        precondition(plan.selectsAll)

        var other = plan
        other.date = plan.date.addingTimeInterval(-90 * 86_400)
        precondition(plan.matches(other, calendar: calendar))
        plan.depth = .custom
        other.depth = .custom
        precondition(!plan.matches(other, calendar: calendar))
        other.date = calendar.startOfDay(for: plan.date)
        precondition(plan.matches(other, calendar: calendar))

        let suite = "octopus-checks-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let storage = ExportPlanStorage(defaults: defaults)
        precondition(storage.read() == nil)
        storage.save(plan)
        precondition(storage.read() == plan)
        precondition(ExportPlanStorage(defaults: nil).read() == nil)
    }

    static func checkEstablishedPairingRecovery(now: Date, calendar: Calendar) throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = SyncStorage(directory: directory)
        let legacy = Receiver(origin: URL(string: "https://192.0.2.1:17844")!, fingerprint: "",
                              stream: UUID(), token: "")
        let restoredLegacy = try JSONDecoder().decode(Receiver.self, from: JSONEncoder().encode(legacy))
        precondition(restoredLegacy.needsInitialState == nil)
        precondition(restoredLegacy.exportPaused == nil)
        var paused = restoredLegacy
        paused.exportPaused = true
        let restoredPause = try JSONDecoder().decode(Receiver.self, from: JSONEncoder().encode(paused))
        precondition(restoredPause == paused)
        precondition(restoredPause.stream == legacy.stream && restoredPause.exportPaused == true)

        func expectRecovery(_ receiver: Receiver) throws {
            do {
                _ = try storage.restore(for: receiver)
                fatalError("A credential with unavailable state bypassed recovery")
            } catch SyncError.missingState {}
        }

        try expectRecovery(restoredLegacy)
        var fresh = legacy
        fresh.needsInitialState = true
        let initial = try storage.restore(for: fresh)
        precondition(initial == nil)

        var state = SyncState(stream: fresh.stream, now: now, metrics: [.bodyMass], calendar: calendar)
        state.nextSequence = 9
        let sample = Sample(id: UUID(), start: now, end: now, source: "fixture", value: 71)
        try state.enqueue([WireChange.put(.bodyMass, sample)!])
        try storage.save(state)

        // A crash between saving state and promoting the credential resumes the saved sequence.
        let pendingPromotion = try storage.restore(for: fresh)
        precondition(pendingPromotion?.nextSequence == 10 && pendingPromotion?.outbox == state.outbox)
        let resumedLegacy = try storage.restore(for: restoredLegacy)
        precondition(resumedLegacy?.outbox == state.outbox)

        var established = fresh
        established.needsInitialState = false
        var unrelated = Receiver(origin: established.origin, fingerprint: "", stream: UUID(), token: "")
        try expectRecovery(unrelated)
        unrelated.needsInitialState = true
        try expectRecovery(unrelated)
        let preserved = try storage.restore(for: established)
        precondition(preserved?.outbox.first?.seq == 9)

        try storage.forget()
        try expectRecovery(established)
    }

    static func checkPermissionDirection(now: Date, calendar: Calendar) throws {
        let start = now.addingTimeInterval(-90 * 86_400)
        let cutoff = now.addingTimeInterval(-30 * 86_400)
        let movedForward = cutoff.addingTimeInterval(86_400)
        let newlyVisible = cutoff.addingTimeInterval(-86_400)
        let oldWeight = Sample(id: UUID(), start: cutoff, end: cutoff, source: "fixture", value: 72)
        let earlierWeight = Sample(id: UUID(), start: newlyVisible, end: newlyVisible, source: "fixture", value: 73)
        var state = SyncState(stream: UUID(), now: now, metrics: [.bodyMass], calendar: calendar, start: start)
        state.records = [.bodyMass: [oldWeight.id: oldWeight]]
        state.anchors = [.bodyMass: Data([7])]

        state.updateLimits([.bodyMass: cutoff])
        state.updateLimits([.bodyMass: movedForward])
        precondition(state.anchors[.bodyMass] == Data([7]))
        try SyncPlanning(before: state, sleep: .init()).apply([.bodyMass: .init()], to: &state)
        precondition(state.records[.bodyMass]?[oldWeight.id] == oldWeight && state.outbox.isEmpty)

        state.updateLimits([.bodyMass: newlyVisible])
        precondition(state.anchors[.bodyMass] == nil)
        try SyncPlanning(before: state, sleep: .init())
            .apply([.bodyMass: .init(added: [earlierWeight.id: earlierWeight, oldWeight.id: oldWeight])], to: &state)
        let batch = try JSONDecoder().decode(Batch.self, from: state.outbox[0].bytes)
        precondition(batch.changes == [WireChange.put(.bodyMass, earlierWeight)!])

        state.updateLimits([.bodyMass: start.addingTimeInterval(-1)])
        state.anchors[.bodyMass] = Data([8])
        state.updateLimits([:])
        precondition(state.anchors[.bodyMass] == Data([8]))
    }

    static func checkWireSleepAdmission(now: Date, calendar: Calendar) throws {
        let start = now.addingTimeInterval(-300)
        let zone = TimeZone(identifier: "Europe/Moscow")!
        let zero = Sample(id: UUID(), start: start, end: start, source: "fixture", timeZone: zone, stage: .core)
        let collapsed = Sample(id: UUID(), start: start, end: start.addingTimeInterval(0.0001),
                               source: "fixture", timeZone: zone, stage: .core)
        let sleep = Sample(id: UUID(), start: start, end: now, source: "fixture", timeZone: zone, stage: .core)
        let weight = Sample(id: UUID(), start: now, end: now, source: "fixture", value: 72)
        precondition(collapsed.end > collapsed.start)
        precondition(WireChange.put(.sleepAnalysis, zero) == nil)
        precondition(WireChange.put(.sleepAnalysis, collapsed) == nil)

        var state = SyncState(stream: UUID(), now: now, metrics: [.sleepAnalysis, .bodyMass], calendar: calendar)
        let sleepDelta = HealthDelta(added: [zero.id: zero, collapsed.id: collapsed, sleep.id: sleep])
        let weightDelta = HealthDelta(added: [weight.id: weight])
        try SyncPlanning(before: state, sleep: sleepDelta)
            .apply([.sleepAnalysis: sleepDelta, .bodyMass: weightDelta], to: &state)
        precondition(state.records[.sleepAnalysis] == [sleep.id: sleep])
        let changes = try state.outbox.flatMap { try JSONDecoder().decode(Batch.self, from: $0.bytes).changes }
        precondition(changes == [WireChange.put(.sleepAnalysis, sleep)!, WireChange.put(.bodyMass, weight)!])
    }

    static func checkSync(now: Date, calendar: Calendar) throws {
        let start = now.addingTimeInterval(-3600)
        let boundary = start.addingTimeInterval(900)
        let end = start.addingTimeInterval(1800)
        let oldSleep = Sample(id: UUID(), start: start, end: boundary, source: "synthetic-watch", stage: .core)
        let newSleep = Sample(id: UUID(), start: boundary, end: end, source: "synthetic-watch", stage: .core)
        func pulse(at date: Date) -> Sample {
            Sample(id: UUID(), start: date, end: date, source: "synthetic-watch", value: 62)
        }
        let oldPulse = pulse(at: start)
        let newPulse = pulse(at: boundary)
        let stream = UUID()
        var state = SyncState(stream: stream, now: now, metrics: [.sleepAnalysis, .heartRate, .bodyMass], calendar: calendar)
        state.records = [.sleepAnalysis: [oldSleep.id: oldSleep], .heartRate: [oldPulse.id: oldPulse]]
        state.limits = [.heartRate: start.addingTimeInterval(60)]
        state.anchors = [.heartRate: Data([1]), .bodyMass: Data([2])]
        state.updateLimits([:])
        precondition(state.anchors[.heartRate] == nil)
        precondition(state.anchors[.bodyMass] == Data([2]))

        let correction = HealthDelta(added: [newSleep.id: newSleep], deleted: [oldSleep.id])
        let planner = SyncPlanning(before: state, sleep: correction)
        let pulseChanges = HealthDelta(added: [oldPulse.id: oldPulse, newPulse.id: newPulse])
        try planner.apply([.sleepAnalysis: correction, .heartRate: pulseChanges, .bodyMass: HealthDelta()], to: &state)
        precondition(state.records[.heartRate] == [newPulse.id: newPulse])
        let packet = state.outbox[0]
        let batch = try JSONDecoder().decode(Batch.self, from: packet.bytes)
        precondition(batch.changes.contains(.remove(.heartRate, id: oldPulse.id)))
        precondition(batch.changes.contains(WireChange.put(.heartRate, newPulse)!))
        precondition(batch.changes.contains(.remove(.sleepAnalysis, id: oldSleep.id)))
        precondition(state.nextSequence == 2)
        precondition(state.acknowledgedChanges == [:])

        var unavailable = planner.before
        try planner.apply([.sleepAnalysis: correction, .heartRate: HealthDelta()], to: &unavailable)
        precondition(unavailable.records[.heartRate] == [oldPulse.id: oldPulse])
        let restored = SyncPlanning(before: unavailable, sleep: .init())
        try restored.apply([.heartRate: pulseChanges], to: &unavailable)
        precondition(unavailable.records[.heartRate] == [newPulse.id: newPulse])

        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = SyncStorage(directory: directory)
        let weight = Sample(id: UUID(), start: start, end: start, source: "fixture", value: 71)
        try state.enqueue([WireChange.put(.bodyMass, weight)!])
        let secondPacket = state.outbox[1]
        try storage.save(state)
        var reloaded = try storage.read(stream: stream)!
        let differentStream = try storage.read(stream: UUID())
        precondition(differentStream == nil && reloaded.outbox == state.outbox)
        let invalid = Receipt(version: 0, stream: stream, seq: packet.seq, batch: UUID(), status: "committed")
        do {
            try reloaded.acknowledge(invalid)
            fatalError("Unrelated acknowledgment removed a packet")
        } catch SyncError.invalidReceipt {
            precondition(reloaded.outbox.first == packet && reloaded.acknowledgedChanges == [:])
        }
        let valid = Receipt(version: 0, stream: stream, seq: packet.seq, batch: packet.id, status: "committed")
        try reloaded.acknowledge(valid, now: now)
        precondition(reloaded.outbox == [secondPacket] && reloaded.lastAcknowledged == now)
        precondition(reloaded.acknowledgedChanges == [.sleepAnalysis: 2, .heartRate: 2])
        try storage.save(reloaded)
        var resumed = try storage.read(stream: stream)!
        do {
            try resumed.acknowledge(valid)
            fatalError("Replayed an acknowledgment after removing its packet")
        } catch SyncError.invalidReceipt {
            precondition(resumed.acknowledgedChanges == reloaded.acknowledgedChanges && resumed.outbox == [secondPacket])
        }
        let second = Receipt(version: 0, stream: stream, seq: secondPacket.seq, batch: secondPacket.id, status: "committed")
        try resumed.acknowledge(second)
        precondition(resumed.outbox.isEmpty && resumed.acknowledgedChanges == [.sleepAnalysis: 2, .heartRate: 2, .bodyMass: 1])
    }

}
