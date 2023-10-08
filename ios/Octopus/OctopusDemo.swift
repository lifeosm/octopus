#if OCTOPUS_UI_SMOKE
import Foundation

/// Launch options of the isolated Smoke app. All records are fictional.
struct SmokeFixture {
    enum Outcome: String { case success, empty, failure, waiting, rejected, limited }
    enum Saved { case readable, locked, missing }

    var paired = false
    var exported = false
    var saved = Saved.readable
    var outcome = Outcome.success
    var rejectsFirstInvitation = false
    var pace = Duration.milliseconds(60)
    var route: OctopusRoute?

    init(arguments: [String] = ProcessInfo.processInfo.arguments) {
        func has(_ option: String) -> Bool { arguments.contains("--octopus-\(option)") }
        exported = has("exported")
        paired = exported || has("paired")
        saved = has("saved-locked") ? .locked : has("saved-missing") ? .missing : .readable
        outcome = arguments.lazy.filter { $0.hasPrefix("--octopus-outcome-") }
            .compactMap { Outcome(rawValue: String($0.dropFirst("--octopus-outcome-".count))) }.first ?? .success
        rejectsFirstInvitation = has("reject-invitation")
        if has("slow") { pace = .seconds(2) }
        route = has("open-metrics") ? .metrics : has("open-mac") ? .mac : has("open-preview") ? .preview : nil
    }

    static let invitation = """
    {"version":0,"url":"https://192.0.2.1:17844","fingerprint":"\(String(repeating: "9b26", count: 16))",\
    "invitation":"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"}
    """
}

@MainActor
struct DemoHealthSource: HistorySource {
    private let now = Date.now
    private var heartRateLimit: Date { now.addingTimeInterval(-20 * 86_400) }

    func authorize(_ metrics: Set<Metric>) async throws {}

    func limits(_ metrics: Set<Metric>) async throws -> [Metric: Date] {
        metrics.contains(.heartRate) ? [.heartRate: heartRateLimit] : [:]
    }

    func earliestSample(_ metric: Metric, from start: Date, until end: Date) async throws -> Date? {
        records(metric).map(\.start).filter { $0 >= start }.min()
    }

    func samples(_ metric: Metric, in range: Range<Date>) async throws -> [Sample] {
        try await Task.sleep(for: .milliseconds(20))
        return records(metric).filter { $0.overlaps(range) && (metric != .heartRate || $0.end >= heartRateLimit) }
    }

    private func records(_ metric: Metric) -> [Sample] {
        let today = Calendar.current.startOfDay(for: now)
        func id(_ day: Int, _ part: Int) -> UUID {
            let index = Metric.allCases.firstIndex(of: metric)!
            return UUID(uuidString: String(format: "00000000-0000-%04x-%04x-%012x", index, part, day))!
        }
        if metric == .bodyMass {
            return stride(from: 2, to: 420, by: 3).map { day in
                let date = today.addingTimeInterval(Double(-day) * 86_400 + 8 * 3_600)
                return Sample(id: id(day, 0), start: date, end: date, source: "demo", value: 72)
            }
        }
        return (1..<240).flatMap { day -> [Sample] in
            let start = today.addingTimeInterval(Double(-day) * 86_400 + 1_800)
            if metric == .sleepAnalysis {
                return [Stage.core, .deep, .core, .rem, .awake, .core, .rem].enumerated().map { part, stage in
                    let begin = start.addingTimeInterval(Double(part) * 3_600)
                    return Sample(id: id(day, part), start: begin, end: begin.addingTimeInterval(3_600),
                                  source: "demo", timeZone: .current, stage: stage)
                }
            }
            return (0..<12).map { part in
                let date = start.addingTimeInterval(Double(part) * 2_000 + 60)
                return Sample(id: id(day, part), start: date, end: date, source: "demo",
                              value: 56 + Double((day + part * 5) % 11))
            }
        }
    }
}
#endif
