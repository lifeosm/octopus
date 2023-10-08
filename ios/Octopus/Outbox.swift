import Foundation

enum SyncError: LocalizedError {
    case invalidReceipt, invalidBatch, rejected(Int), unavailable, missingState

    var errorDescription: String? {
        switch self {
        case .invalidReceipt: "The receiver returned an invalid acknowledgment. The packet is still queued."
        case .invalidBatch: "Could not serialize a sync packet."
        case .rejected(401): "The Mac no longer accepts this pairing. Check it in indexit before pairing again. Unsent work is still queued."
        case .rejected(let status): "The receiver returned HTTP \(status). The packet is still queued."
        case .unavailable: "HealthKit could not read changes. Sync will retry later."
        case .missingState: "Octopus could not recover the sync history for this pairing."
        }
    }
}

struct WireChange: Codable, Equatable {
    private static let zoneIdentifiers = Set(TimeZone.knownTimeZoneIdentifiers).union(["UTC", "GMT"])
    enum Operation: String, Codable { case put, remove }

    enum Value: Codable, Equatable {
        case quantity(Double), stage(String)

        init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let number = try? container.decode(Double.self) { self = .quantity(number) }
            else { self = .stage(try container.decode(String.self)) }
        }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            switch self {
            case .quantity(let value): try container.encode(value)
            case .stage(let stage): try container.encode(stage)
            }
        }
    }

    let op: Operation
    let type: Metric
    let id: String
    var start: String?
    var end: String?
    var source: String?
    var value: Value?
    var unit: String?
    var timeZone: String?

    static func remove(_ metric: Metric, id: UUID) -> Self {
        Self(op: .remove, type: metric, id: id.uuidString.lowercased())
    }

    static func put(_ metric: Metric, _ sample: Sample) -> Self? {
        let value: Value
        if let stage = sample.stage {
            let name = switch stage {
            case .inBed: "inBed"
            case .awake: "awake"
            case .unspecified: "asleepUnspecified"
            case .rem: "asleepREM"
            case .core: "asleepCore"
            case .deep: "asleepDeep"
            }
            value = .stage(name)
        } else if let quantity = sample.value, quantity.isFinite {
            value = .quantity(quantity)
        } else {
            return nil
        }
        let unit: String? = switch metric {
        case .sleepAnalysis: nil
        case .heartRate, .respiratoryRate: "count/min"
        case .appleSleepingWristTemperature: "degC"
        default: metric.unit
        }
        let formatter = Date.ISO8601FormatStyle(timeZoneSeparator: .colon, includingFractionalSeconds: true,
                                                  timeZone: sample.timeZone ?? .gmt)
        let start = sample.start.formatted(formatter)
        let end = sample.end.formatted(formatter)
        if metric == .sleepAnalysis {
            guard sample.stage != nil, sample.end > sample.start,
                  let wireStart = try? formatter.parse(start), let wireEnd = try? formatter.parse(end),
                  wireEnd > wireStart else { return nil }
        }
        let zone = sample.timeZone?.identifier
        return Self(op: .put, type: metric, id: sample.id.uuidString.lowercased(),
                    start: start, end: end, source: sample.source, value: value, unit: unit,
                    timeZone: zone.flatMap { zoneIdentifiers.contains($0) && $0.utf8.count <= 128 ? $0 : nil })
    }
}

struct Batch: Codable {
    let version: Int
    let stream: UUID
    let seq: Int
    let batch: UUID
    let changes: [WireChange]

    func encoded() throws -> Data {
        struct Payload: Encodable {
            let version: Int
            let stream: String
            let seq: Int
            let batch: String
            let changes: [WireChange]
        }
        let payload = Payload(version: version, stream: stream.uuidString.lowercased(),
                              seq: seq, batch: batch.uuidString.lowercased(), changes: changes)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(payload)
    }
}

struct PendingBatch: Codable, Equatable {
    let seq: Int
    let id: UUID
    let bytes: Data
}

struct Receipt: Codable {
    let version: Int
    let stream: UUID
    let seq: Int
    let batch: UUID
    let status: String

    func validates(_ pending: PendingBatch, stream expectedStream: UUID) -> Bool {
        version == 0 && stream == expectedStream && seq == pending.seq
            && batch == pending.id && status == "committed"
    }
}

struct SyncState: Codable {
    let stream: UUID
    private(set) var start: Date
    let importedThrough: Date
    private(set) var allAvailableHistory: Bool?
    // Missing in states saved before the period could change within a pairing.
    private(set) var depth: HistoryDepth?
    let calendar: Calendar
    private(set) var metrics: Set<Metric>
    var aliases = SourceAliases()
    var anchors: [Metric: Data] = [:]
    var limits: [Metric: Date] = [:]
    var records: [Metric: [UUID: Sample]] = [:]
    var nextSequence = 1
    var outbox: [PendingBatch] = []
    var lastAcknowledged: Date?
    var blockedStatus: Int?
    // Older streams can show their last ACK without attributing counts to earlier batches.
    private(set) var acknowledgedChanges: [Metric: Int]? = [:]
    var hasCompletedRead: Bool?

    var scope: HistoryDepth { depth ?? (allAvailableHistory == true ? .all : .custom) }

    init(stream: UUID, now: Date, metrics: Set<Metric>, calendar: Calendar,
         start: Date? = nil, depth: HistoryDepth = .twoYears) {
        self.stream = stream
        importedThrough = now
        self.depth = depth
        allAvailableHistory = depth == .all
        self.start = start ?? depth.lowerBound(now: now, calendar: calendar, customDate: now, earliest: .distantPast)
        self.calendar = calendar
        self.metrics = metrics
    }

    /// Applies a new choice to the same stream. The queue, the sequence and the known records stay,
    /// so a wider choice sends only what the Mac has not received and a narrower one removes nothing there.
    mutating func adopt(metrics chosen: Set<Metric>, depth chosenDepth: HistoryDepth, start chosenStart: Date) {
        // A rolling period moves forward every day. The window already covers it.
        let covered = chosenDepth == scope && (chosenDepth == .custom ? chosenStart == start : chosenStart >= start)
        if !covered {
            start = chosenStart
            anchors.removeAll()
            hasCompletedRead = false
        }
        depth = chosenDepth
        allAvailableHistory = chosenDepth == .all
        if !chosen.isSubset(of: metrics) { hasCompletedRead = false }
        for metric in metrics.subtracting(chosen) {
            anchors.removeValue(forKey: metric)
            limits.removeValue(forKey: metric)
        }
        metrics = chosen
        // An empty metric may have been hidden by iOS. Its anchor would skip older records once access is granted.
        for metric in chosen where records[metric, default: [:]].isEmpty { anchors.removeValue(forKey: metric) }
    }

    mutating func updateLimits(_ dates: [Metric: Date]) {
        for metric in metrics {
            let previous = max(start, limits[metric] ?? start)
            let available = max(start, dates[metric] ?? start)
            if available < previous { anchors.removeValue(forKey: metric) }
        }
        limits = dates
    }

    mutating func enqueue(_ changes: [WireChange]) throws {
        for offset in stride(from: 0, to: changes.count, by: 512) {
            let slice = Array(changes[offset..<min(changes.count, offset + 512)])
            let batch = Batch(version: 0, stream: stream, seq: nextSequence, batch: UUID(), changes: slice)
            let bytes = try batch.encoded()
            guard bytes.count <= 1_048_576 else { throw SyncError.invalidBatch }
            outbox.append(PendingBatch(seq: batch.seq, id: batch.batch, bytes: bytes))
            nextSequence += 1
        }
    }

    /// Returns the number of changes the Mac confirmed.
    @discardableResult
    mutating func acknowledge(_ receipt: Receipt, now: Date = .now) throws -> Int {
        guard let pending = outbox.first, receipt.validates(pending, stream: stream) else {
            throw SyncError.invalidReceipt
        }
        let batch = try JSONDecoder().decode(Batch.self, from: pending.bytes)
        if var counts = acknowledgedChanges {
            for change in batch.changes { counts[change.type, default: 0] += 1 }
            acknowledgedChanges = counts
        }
        outbox.removeFirst()
        lastAcknowledged = now
        return batch.changes.count
    }
}

struct SyncStorage {
    let directory: URL
    private var file: URL { directory.appending(path: "health-sync.json") }

    init(directory: URL = URL.applicationSupportDirectory.appending(path: "OctopusSync", directoryHint: .isDirectory)) {
        self.directory = directory
    }

    func read(stream: UUID) throws -> SyncState? {
        guard let state = try readState() else { return nil }
        return state.stream == stream ? state : nil
    }

    func restore(for receiver: Receiver) throws -> SyncState? {
        if let state = try readState() {
            guard state.stream == receiver.stream else { throw SyncError.missingState }
            return state
        }
        guard receiver.needsInitialState == true else { throw SyncError.missingState }
        return nil
    }

    private func readState() throws -> SyncState? {
        let data: Data
        do { data = try Data(contentsOf: file) }
        catch let error as CocoaError where error.code == .fileReadNoSuchFile { return nil }
        return try JSONDecoder().decode(SyncState.self, from: data)
    }

    func save(_ state: SyncState) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var url = directory
        var attributes = URLResourceValues()
        attributes.isExcludedFromBackup = true
        try url.setResourceValues(attributes)
        let bytes = try JSONEncoder().encode(state)
        try bytes.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    func forget() throws {
        do { try FileManager.default.removeItem(at: file) }
        catch let error as CocoaError where error.code == .fileNoSuchFile {}
    }
}

struct BatchTransport {
    let receiver: Receiver

    func send(_ pending: PendingBatch) async throws -> Receipt {
        let http = ReceiverHTTP(origin: receiver.origin, fingerprint: receiver.fingerprint)
        var request = http.request(path: "v0/batches", credential: receiver.token)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = pending.bytes
        let (data, urlResponse) = try await http.send(request)
        guard let response = urlResponse as? HTTPURLResponse else { throw SyncError.invalidReceipt }
        guard response.statusCode == 200 else { throw SyncError.rejected(response.statusCode) }
        guard data.count <= 4096, let receipt = try? JSONDecoder().decode(Receipt.self, from: data),
              receipt.validates(pending, stream: receiver.stream) else { throw SyncError.invalidReceipt }
        return receipt
    }
}
