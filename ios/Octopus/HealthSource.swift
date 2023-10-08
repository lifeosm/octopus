import Foundation
import HealthKit

@MainActor
final class HealthSource: HistorySource {
    private let store = HKHealthStore()
    var sourceAliases = SourceAliases()

    private func sourceAlias(for sample: HKSample) -> String {
        let device = sample.device.map {
            SourceAliases.Device(localIdentifier: $0.localIdentifier, manufacturer: $0.manufacturer,
                                 model: $0.model, hardwareVersion: $0.hardwareVersion)
        }
        return sourceAliases.alias(bundle: sample.sourceRevision.source.bundleIdentifier,
                                   product: sample.sourceRevision.productType, device: device)
    }

    func authorize(_ metrics: Set<Metric>) async throws {
        guard HKHealthStore.isHealthDataAvailable() else { throw HistoryReadError.unavailable }
        sourceAliases = SourceAliases()
        try await store.requestAuthorization(toShare: [], read: Set(metrics.map(type)))
    }

    func limits(_ metrics: Set<Metric>) async throws -> [Metric: Date] {
        let dates: [HKObjectType: Date] = try await withCheckedThrowingContinuation { continuation in
            store.getEarliestAuthorizedSampleDate(for: Set(metrics.map(type))) { dates, error in
                if let error { continuation.resume(throwing: error) }
                else if let dates { continuation.resume(returning: dates) }
                else { continuation.resume(throwing: HistoryReadError.historyLimit) }
            }
        }
        return Dictionary(uniqueKeysWithValues: metrics.compactMap { metric in
            dates[type(metric)].map { (metric, $0) }
        })
    }

    func earliestPermittedDate() -> Date {
        store.earliestPermittedSampleDate()
    }

    func earliestSample(_ metric: Metric, from start: Date, until end: Date) async throws -> Date? {
        let predicate = HKQuery.predicateForSamples(withStart: start == .distantPast ? nil : start, end: end)
        let descriptor = HKSampleQueryDescriptor(predicates: [.sample(type: type(metric), predicate: predicate)],
                                                  sortDescriptors: [SortDescriptor(\.startDate)], limit: 1)
        return try await descriptor.result(for: store).first?.startDate
    }

    func samples(_ metric: Metric, in range: Range<Date>) async throws -> [Sample] {
        let predicate = HKQuery.predicateForSamples(withStart: range.lowerBound,
                                                      end: range.upperBound)
        let descriptor = HKSampleQueryDescriptor(predicates: [.sample(type: type(metric), predicate: predicate)],
                                                  sortDescriptors: [])
        let samples = try await descriptor.result(for: store)
        try Task.checkCancellation()
        return samples.map { normalize($0, metric: metric) }.filter { $0.overlaps(range) }
    }

    func changes(_ metric: Metric, since start: Date, anchor: Data?,
                 retaining: (Date, Date, UUID) -> Bool) async throws -> (HealthDelta, Data) {
        guard HKHealthStore.isHealthDataAvailable() else { throw HistoryReadError.unavailable }
        var position: HKQueryAnchor?
        if let anchor {
            guard let restored = try NSKeyedUnarchiver.unarchivedObject(ofClass: HKQueryAnchor.self, from: anchor) else {
                throw SyncError.unavailable
            }
            position = restored
        }
        let query = HKQuery.predicateForSamples(withStart: start, end: nil)
        let pageLimit = 1024
        var delta = HealthDelta()
        while true {
            try Task.checkCancellation()
            let descriptor = HKAnchoredObjectQueryDescriptor(predicates: [.sample(type: type(metric), predicate: query)],
                                                              anchor: position, limit: pageLimit)
            let result = try await descriptor.result(for: store)
            delta.deleted.formUnion(result.deletedObjects.map(\.uuid))
            for record in result.addedSamples where retaining(record.startDate, record.endDate, record.uuid) {
                let sample = normalize(record, metric: metric)
                delta.added[sample.id] = sample
            }
            if result.addedSamples.count + result.deletedObjects.count < pageLimit {
                return (delta, try NSKeyedArchiver.archivedData(withRootObject: result.newAnchor,
                                                               requiringSecureCoding: true))
            }
            guard result.newAnchor != position else { throw SyncError.unavailable }
            position = result.newAnchor
        }
    }

    func observe(_ metrics: Set<Metric>, handler: @escaping @Sendable () async -> Void) async -> [HKObserverQuery] {
        var queries: [HKObserverQuery] = []
        for metric in metrics {
            let sampleType = type(metric)
            let query = HKObserverQuery(sampleType: sampleType, predicate: nil) { _, completion, error in
                guard error == nil else {
                    completion()
                    return
                }
                // A locked health store or unavailable receiver must not hold the callback indefinitely.
                let completion = ObserverCompletion(completion)
                Task {
                    defer { completion.finish() }
                    await handler()
                }
                Task {
                    try? await Task.sleep(for: .seconds(15))
                    completion.finish()
                }
            }
            store.execute(query)
            queries.append(query)
            #if OCTOPUS_BACKGROUND_SYNC
            try? await store.enableBackgroundDelivery(for: sampleType, frequency: .hourly)
            #endif
        }
        return queries
    }

    func stopObserving(_ queries: [HKObserverQuery]) async {
        for query in queries { store.stop(query) }
        #if OCTOPUS_BACKGROUND_SYNC
        try? await store.disableAllBackgroundDelivery()
        #endif
    }

    private func normalize(_ sample: HKSample, metric: Metric) -> Sample {
        var result = Sample(id: sample.uuid, start: sample.startDate, end: sample.endDate,
                            source: sourceAlias(for: sample))
        if let zone = sample.metadata?[HKMetadataKeyTimeZone] as? String {
            result.timeZone = TimeZone(identifier: zone)
        }
        if let sleep = sample as? HKCategorySample {
            result.stage = switch HKCategoryValueSleepAnalysis(rawValue: sleep.value) {
            case .inBed: .inBed
            case .awake: .awake
            case .asleepUnspecified: .unspecified
            case .asleepREM: .rem
            case .asleepCore: .core
            case .asleepDeep: .deep
            default: nil
            }
        }
        if let quantity = sample as? HKQuantitySample, let unit = unit(metric) {
            result.value = metric.displayValue(quantity.quantity.doubleValue(for: unit))
        }
        return result
    }

    private func type(_ metric: Metric) -> HKSampleType {
        switch metric {
        case .sleepAnalysis: HKCategoryType(.sleepAnalysis)
        case .bodyMass: HKQuantityType(.bodyMass)
        case .heartRate: HKQuantityType(.heartRate)
        case .respiratoryRate: HKQuantityType(.respiratoryRate)
        case .oxygenSaturation: HKQuantityType(.oxygenSaturation)
        case .appleSleepingWristTemperature: HKQuantityType(.appleSleepingWristTemperature)
        case .heartRateVariabilityRMSSD: HKQuantityType(.heartRateVariabilityRMSSD)
        case .heartRateVariabilitySDNN: HKQuantityType(.heartRateVariabilitySDNN)
        }
    }

    private func unit(_ metric: Metric) -> HKUnit? {
        switch metric {
        case .sleepAnalysis: nil
        case .bodyMass: .gramUnit(with: .kilo)
        case .heartRate, .respiratoryRate: HKUnit.count().unitDivided(by: .minute())
        case .oxygenSaturation: .percent()
        case .appleSleepingWristTemperature: .degreeCelsius()
        case .heartRateVariabilityRMSSD, .heartRateVariabilitySDNN: .secondUnit(with: .milli)
        }
    }
}

private final class ObserverCompletion: @unchecked Sendable {
    private let lock = NSLock()
    private var completion: (() -> Void)?

    init(_ completion: @escaping () -> Void) {
        self.completion = completion
    }

    func finish() {
        lock.lock()
        let handler = completion
        completion = nil
        lock.unlock()
        handler?()
    }
}
