import Foundation
import Observation

enum Metric: String, CaseIterable, Codable, Identifiable {
    case bodyMass, sleepAnalysis, heartRate, respiratoryRate, oxygenSaturation
    case appleSleepingWristTemperature, heartRateVariabilityRMSSD, heartRateVariabilitySDNN

    var id: Self { self }
    var title: String {
        switch self {
        case .bodyMass: "Weight"
        case .sleepAnalysis: "Sleep"
        case .heartRate: "Heart rate"
        case .respiratoryRate: "Respiratory rate"
        case .oxygenSaturation: "Oxygen saturation"
        case .appleSleepingWristTemperature: "Wrist temperature"
        case .heartRateVariabilityRMSSD: "HRV · RMSSD"
        case .heartRateVariabilitySDNN: "HRV · SDNN"
        }
    }
    func displayValue(_ value: Double) -> Double {
        self == .oxygenSaturation ? value * 100 : value
    }

    var isVital: Bool { self != .bodyMass && self != .sleepAnalysis }
    var unit: String {
        switch self {
        case .bodyMass: "kg"
        case .sleepAnalysis: ""
        case .heartRate, .respiratoryRate: "/min"
        case .oxygenSaturation: "%"
        case .appleSleepingWristTemperature: "°C"
        case .heartRateVariabilityRMSSD, .heartRateVariabilitySDNN: "ms"
        }
    }
}

enum Stage: String, CaseIterable, Codable {
    case inBed = "In bed"
    case awake = "Awake"
    case unspecified = "Asleep"
    case rem = "REM"
    case core = "Core"
    case deep = "Deep"

    var isAsleep: Bool { self != .inBed && self != .awake }
}

struct SourceAliases: Codable {
    struct Device: Hashable, Codable {
        let localIdentifier: String?
        let manufacturer: String?
        let model: String?
        let hardwareVersion: String?
    }

    private struct Key: Hashable, Codable {
        let bundle: String
        let product: String?
        let device: Device?
    }

    private var aliases: [Key: String] = [:]

    mutating func alias(bundle: String, product: String?, device: Device?) -> String {
        let key = Key(bundle: bundle, product: product, device: device)
        if let alias = aliases[key] { return alias }
        let alias = UUID().uuidString
        aliases[key] = alias
        return alias
    }
}

struct Sample: Identifiable, Codable, Equatable {
    let id: UUID
    let start: Date
    let end: Date
    let source: String
    var timeZone: TimeZone? = nil
    var stage: Stage? = nil
    var value: Double? = nil

    func overlaps(_ range: Range<Date>) -> Bool {
        start < range.upperBound && (start == end ? start >= range.lowerBound : end > range.lowerBound)
    }
}

struct Night: Identifiable {
    var id: UUID { stages[0].id }
    let stages: [Sample]
    let range: Range<Date>
    let asleep: TimeInterval
    let wakeDay: DateComponents
    let wakeTimeZone: TimeZone?

    static func episodes(from samples: [Sample], calendar: Calendar) -> [Self] {
        func episode(_ stageSamples: [Sample], inBed: [Sample], end: Date) -> Self? {
            let start = stageSamples[0].start
            let asleep = unionDuration(stageSamples.filter { $0.stage?.isAsleep == true })
            guard start < end, asleep > 0 else { return nil }
            let range = start..<end
            var wakeCalendar = calendar
            let finalSample = stageSamples.max {
                ($0.end, $0.start, $0.id.uuidString) < ($1.end, $1.start, $1.id.uuidString)
            }
            let wakeTimeZone = finalSample?.timeZone
            if let wakeTimeZone { wakeCalendar.timeZone = wakeTimeZone }
            return Night(stages: stageSamples + inBed.filter { $0.overlaps(range) },
                         range: range, asleep: asleep,
                         wakeDay: wakeCalendar.dateComponents([.year, .month, .day], from: end),
                         wakeTimeZone: wakeTimeZone)
        }

        let bySource = Dictionary(grouping: samples.filter { $0.start < $0.end }, by: \.source)
        let candidates = bySource.values.flatMap { source -> [Night] in
            let inBed = source.filter { $0.stage == .inBed }
            let stages = source.filter { $0.stage != nil && $0.stage != .inBed }
                .sorted { ($0.start, $0.end, $0.id.uuidString) < ($1.start, $1.end, $1.id.uuidString) }
            var result: [Night] = []
            var current: [Sample] = []
            var end = Date.distantPast
            for stage in stages {
                if !current.isEmpty && stage.start.timeIntervalSince(end) > 90 * 60 {
                    if let night = episode(current, inBed: inBed, end: end) { result.append(night) }
                    current.removeAll()
                    end = .distantPast
                }
                current.append(stage)
                end = max(end, stage.end)
            }
            if !current.isEmpty, let night = episode(current, inBed: inBed, end: end) { result.append(night) }
            return result
        }
        let ranked = candidates.sorted {
            if $0.asleep != $1.asleep { return $0.asleep > $1.asleep }
            if $0.range.lowerBound != $1.range.lowerBound { return $0.range.lowerBound < $1.range.lowerBound }
            return $0.id.uuidString < $1.id.uuidString
        }
        var selected: [Night] = []
        for night in ranked where !selected.contains(where: { $0.range.overlaps(night.range) }) {
            selected.append(night)
        }
        return selected.sorted { $0.range.upperBound > $1.range.upperBound }
    }

    static func unionDuration(_ samples: [Sample]) -> TimeInterval {
        var total: TimeInterval = 0
        var end = Date.distantPast
        for sample in samples.sorted(by: { $0.start < $1.start }) {
            total += max(0, sample.end.timeIntervalSince(max(end, sample.start)))
            end = max(end, sample.end)
        }
        return total
    }
}

struct NightWindows {
    let ranges: [Range<Date>]

    init(_ ranges: [Range<Date>]) {
        self.ranges = ranges.sorted { $0.lowerBound < $1.lowerBound }
    }

    func contains(start: Date, end: Date) -> Bool {
        var low = 0
        var high = ranges.count
        while low < high {
            let middle = (low + high) / 2
            if ranges[middle].upperBound <= start { low = middle + 1 }
            else { high = middle }
        }
        guard low < ranges.count, start < ranges[low].upperBound else { return false }
        return start == end ? start >= ranges[low].lowerBound : end > ranges[low].lowerBound
    }
}

// Raw values are saved with the export plan and the sync state.
enum HistoryDepth: String, CaseIterable, Codable, Identifiable {
    case month, year, twoYears, all, custom

    var id: Self { self }
    var title: String {
        switch self {
        case .month: "30 days"
        case .year: "1 year"
        case .twoYears: "2 years"
        case .all: "All"
        case .custom: "Since…"
        }
    }

    func lowerBound(now: Date, calendar: Calendar, customDate: Date, earliest: Date) -> Date {
        let chosen: Date
        switch self {
        case .month: chosen = calendar.date(byAdding: .day, value: -30, to: now) ?? now
        case .year: chosen = calendar.date(byAdding: .year, value: -1, to: now) ?? now
        case .twoYears: chosen = calendar.date(byAdding: .year, value: -2, to: now) ?? now
        case .custom: chosen = calendar.startOfDay(for: customDate)
        case .all: chosen = earliest
        }
        return min(max(earliest, chosen), now)
    }
}

struct Coverage {
    let first: Date?
    let last: Date?
    let count: Int
    let months: [Month]
    let limitedFrom: Date?
    let nightCount: Int?

    struct Month: Identifiable {
        let range: Range<Date>
        let count: Int
        var id: Date { range.lowerBound }
    }

    init(samples: [Sample], windows: [Range<Date>], limitedFrom: Date?, nightCount: Int?) {
        first = samples.map(\.start).min()
        last = samples.map(\.end).max()
        count = samples.count
        months = windows.map { range in
            Month(range: range, count: samples.count(where: { $0.overlaps(range) }))
        }
        self.limitedFrom = limitedFrom
        self.nightCount = nightCount
    }

    static func windows(endingAt end: Date, calendar: Calendar) -> [Range<Date>] {
        let start = HistoryDepth.twoYears.lowerBound(now: end, calendar: calendar, customDate: end, earliest: .distantPast)
        return windows(startingAt: start, endingAt: end, calendar: calendar)
    }

    static func windows(startingAt lowerBound: Date, endingAt end: Date, calendar: Calendar) -> [Range<Date>] {
        var start = lowerBound
        var result: [Range<Date>] = []
        while start < end, let month = calendar.dateInterval(of: .month, for: start) {
            let next = min(month.end, end)
            guard start < next else { break }
            result.append(start..<next)
            start = next
        }
        return result
    }
}

@MainActor
protocol HistorySource {
    func authorize(_ metrics: Set<Metric>) async throws
    func limits(_ metrics: Set<Metric>) async throws -> [Metric: Date]
    func earliestSample(_ metric: Metric, from start: Date, until end: Date) async throws -> Date?
    func samples(_ metric: Metric, in range: Range<Date>) async throws -> [Sample]
}

enum HistoryReadError: Error {
    case unavailable, historyLimit
}

@MainActor
@Observable
final class HistoryScan {
    enum Outcome {
        case coverage(Coverage)
        case failed(String)
    }

    var outcomes: [Metric: Outcome] = [:]
    var analyzedRange: Range<Date>?
    var nights: [Night] = []
    var vitals: [Metric: [Sample]] = [:]
    var completed = 0
    var total = 0
    var message: String?

    func run(_ requested: Set<Metric>, source: any HistorySource,
             depth: HistoryDepth = .twoYears, customDate: Date = .now,
             now: Date = .now, calendar: Calendar = .current) async {
        outcomes = [:]
        analyzedRange = nil
        nights = []
        vitals = [:]
        completed = 0
        message = nil
        let metrics = [Metric.sleepAnalysis] + Metric.allCases.filter { $0 != .sleepAnalysis }
        let selected = metrics.filter { requested.contains($0) }
        total = 0
        do {
            try await source.authorize(requested)
            try Task.checkCancellation()
            var limits: [Metric: Date] = [:]
            do {
                limits = try await source.limits(requested)
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                message = "Could not check history limits."
            }
            var start = depth.lowerBound(now: now, calendar: calendar, customDate: customDate, earliest: .distantPast)
            if depth == .all {
                var first: Date?
                for metric in selected {
                    try Task.checkCancellation()
                    do {
                        let lower = limits[metric] ?? .distantPast
                        if lower < now, let date = try await source.earliestSample(metric, from: lower, until: now) {
                            first = min(first ?? date, date)
                        }
                    } catch is CancellationError {
                        throw CancellationError()
                    } catch {
                        outcomes[metric] = .failed("HealthKit could not find the start of this metric’s history.")
                    }
                }
                start = first ?? now
            }
            if start < now { analyzedRange = start..<now }
            let windows = Coverage.windows(startingAt: start, endingAt: now, calendar: calendar)
            total = selected.count * windows.count
            for metric in selected {
                let initialProgress = completed
                do {
                    try Task.checkCancellation()
                    if case .failed = outcomes[metric] {
                        completed = initialProgress + windows.count
                        continue
                    }
                    if metric.isVital, case .failed = outcomes[.sleepAnalysis] {
                        outcomes[metric] = .failed("Sleep data could not be read. Nighttime coverage is unavailable.")
                        completed = initialProgress + windows.count
                        continue
                    }
                    var unique: [UUID: Sample] = [:]
                    let limit = limits[metric]
                    let nightWindows = NightWindows(metric.isVital ? nights.map(\.range) : [])
                    for window in windows {
                        try Task.checkCancellation()
                        // HealthKit limits recent access by sample end, so preserve overlapping intervals.
                        if limit.map({ $0 <= window.upperBound }) ?? true,
                           !metric.isVital || nightWindows.contains(start: window.lowerBound, end: window.upperBound) {
                            let records = try await source.samples(metric, in: window)
                            try Task.checkCancellation()
                            for record in records where !metric.isVital || nightWindows.contains(start: record.start, end: record.end) {
                                unique[record.id] = record
                            }
                        }
                        completed += 1
                    }
                    let records = Array(unique.values)
                    if metric == .sleepAnalysis { nights = Night.episodes(from: records, calendar: calendar) }
                    if metric.isVital { vitals[metric] = records }
                    outcomes[metric] = .coverage(Coverage(samples: records, windows: windows,
                                                          limitedFrom: limit,
                                                          nightCount: metric == .sleepAnalysis ? Set(nights.map(\.wakeDay)).count : nil))
                } catch is CancellationError {
                    throw CancellationError()
                } catch {
                    outcomes[metric] = .failed("HealthKit could not read this metric.")
                    completed = initialProgress + windows.count
                }
            }
        } catch is CancellationError {
            message = "Scan cancelled. Completed metrics are shown."
        } catch HistoryReadError.unavailable {
            message = "HealthKit is unavailable on this device."
        } catch {
            message = "Could not request read access to HealthKit."
        }
    }
}
