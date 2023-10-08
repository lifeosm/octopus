import Foundation

/// The one choice behind every screen: which metrics to export and how far back.
struct ExportPlan: Codable, Equatable {
    var metrics = Set(Metric.allCases)
    var depth = HistoryDepth.month
    var date = Calendar.current.date(byAdding: .year, value: -1, to: .now) ?? .now

    var isReady: Bool { !metrics.isEmpty }
    var selectsAll: Bool { metrics.count == Metric.allCases.count }

    mutating func selectAll() { metrics = Set(Metric.allCases) }
    mutating func clear() { metrics = [] }

    /// Vitals are matched to nights, so they need Sleep and leave together with it.
    mutating func set(_ metric: Metric, selected: Bool) {
        if selected {
            metrics.insert(metric)
            if metric.isVital { metrics.insert(.sleepAnalysis) }
        } else {
            metrics.remove(metric)
            if metric == .sleepAnalysis { metrics = metrics.filter { !$0.isVital } }
        }
    }

    func start(now: Date = .now, calendar: Calendar = .current, earliest: Date = .distantPast) -> Date {
        depth.lowerBound(now: now, calendar: calendar, customDate: date, earliest: earliest)
    }

    /// Dates matter only for a custom start, and only by day.
    func matches(_ other: Self, calendar: Calendar = .current) -> Bool {
        metrics == other.metrics && depth == other.depth
            && (depth != .custom || calendar.isDate(date, inSameDayAs: other.date))
    }
}

/// Remembers the choice between launches and across pairings.
struct ExportPlanStorage {
    var defaults: UserDefaults? = .standard
    private let key = "export-plan"

    func read() -> ExportPlan? {
        defaults?.data(forKey: key).flatMap { try? JSONDecoder().decode(ExportPlan.self, from: $0) }
    }

    func save(_ plan: ExportPlan) {
        guard let data = try? JSONEncoder().encode(plan) else { return }
        defaults?.set(data, forKey: key)
    }
}
