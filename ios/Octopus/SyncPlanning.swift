import Foundation

struct HealthDelta {
    var added: [UUID: Sample] = [:]
    var deleted: Set<UUID> = []
}

struct SyncPlanning {
    let before: SyncState
    private let sleep: HealthDelta

    init(before: SyncState, sleep: HealthDelta) {
        self.before = before
        self.sleep = HealthDelta(added: sleep.added.filter { WireChange.put(.sleepAnalysis, $0.value) != nil },
                                 deleted: sleep.deleted)
    }

    var previousNights: [Range<Date>] { nights(before.records[.sleepAnalysis] ?? [:]) }
    var updatedNights: [Range<Date>] {
        nights(applying(sleep, to: before.records[.sleepAnalysis] ?? [:], admitted: { _ in true }))
    }

    private func nights(_ records: [UUID: Sample]) -> [Range<Date>] {
        Night.episodes(from: Array(records.values), calendar: before.calendar).map(\.range)
    }

    private func applying(_ delta: HealthDelta, to old: [UUID: Sample],
                          admitted: (Sample) -> Bool) -> [UUID: Sample] {
        var updated = old
        for sample in delta.added.values where admitted(sample) { updated[sample.id] = sample }
        for id in delta.deleted { updated.removeValue(forKey: id) }
        return updated
    }

    func apply(_ deltas: [Metric: HealthDelta], to state: inout SyncState) throws {
        let newNights = NightWindows(updatedNights)
        var changes: [(WireChange, Date)] = []
        for metric in Metric.allCases where state.metrics.contains(metric) {
            guard let incoming = deltas[metric] else { continue }
            let delta = metric == .sleepAnalysis ? sleep : incoming
            let old = state.records[metric] ?? [:]
            var updated = applying(delta, to: old) { sample in
                if metric == .sleepAnalysis { return true }
                guard sample.value?.isFinite == true else { return false }
                return !metric.isVital || newNights.contains(start: sample.start, end: sample.end)
            }
            if metric.isVital {
                // Re-evaluate only records that are still individually visible in HealthKit.
                // A missing result can mean a change in permission and cannot remove a record.
                for sample in delta.added.values where old[sample.id] != nil &&
                    (state.limits[metric].map { sample.end >= $0 } ?? true) &&
                    !newNights.contains(start: sample.start, end: sample.end) {
                    updated.removeValue(forKey: sample.id)
                }
            }
            for (id, sample) in old where updated[id] == nil {
                changes.append((.remove(metric, id: id), sample.start))
            }
            for (id, sample) in updated where old[id] != sample {
                if let put = WireChange.put(metric, sample) { changes.append((put, sample.start)) }
            }
            state.records[metric] = updated
        }
        let recent = state.calendar.date(byAdding: .day, value: -7, to: state.importedThrough) ?? state.start
        func group(_ date: Date) -> Int {
            if date >= state.importedThrough { return 2 }
            return date >= recent ? 0 : 1
        }
        let ordered = changes.sorted {
            (group($0.1), $0.1, $0.0.type.rawValue, $0.0.id) < (group($1.1), $1.1, $1.0.type.rawValue, $1.0.id)
        }
        for part in 0..<3 {
            try state.enqueue(ordered.filter { group($0.1) == part }.map(\.0))
        }
    }
}
