import Foundation

@main
struct ReceiverSmoke {
    private struct Fixture: Decodable { let batches: [Batch] }

    static func main() async {
        guard CommandLine.arguments.count == 3 else {
            print("Usage: receiver-smoke invitation.json sample.json")
            exit(2)
        }
        do {
            try await check(invitationPath: CommandLine.arguments[1], fixturePath: CommandLine.arguments[2])
        } catch {
            print("Receiver smoke failed.")
            exit(1)
        }
    }

    private static func check(invitationPath: String, fixturePath: String) async throws {
        let invitationData = try Data(contentsOf: URL(fileURLWithPath: invitationPath))
        let invitation = try JSONDecoder().decode(PairingInvitation.self, from: invitationData)
        let fixture = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: URL(fileURLWithPath: fixturePath)))
        let receiver = try await ReceiverPairing().pair(invitation)
        let transport = BatchTransport(receiver: receiver)
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = SyncStorage(directory: directory)
        var state = SyncState(stream: receiver.stream, now: .now, metrics: [], calendar: .current)
        state.outbox = try fixture.batches.map { original in
            let updated = Batch(version: original.version, stream: receiver.stream, seq: original.seq,
                                batch: original.batch, changes: original.changes)
            return PendingBatch(seq: updated.seq, id: updated.batch, bytes: try updated.encoded())
        }
        state.nextSequence = 3
        try storage.save(state)

        let first = state.outbox[0]
        _ = try await transport.send(first)
        print("Sequence 1 committed")

        guard var reloaded = try storage.read(stream: receiver.stream), reloaded.outbox == state.outbox else {
            throw SyncError.invalidBatch
        }
        let replay = try await transport.send(reloaded.outbox[0])
        try reloaded.acknowledge(replay)
        try storage.save(reloaded)
        print("Exact bytes survived reload and sequence 1 replay committed")

        guard var final = try storage.read(stream: receiver.stream), final.outbox.count == 1,
              final.outbox[0].seq == 2 else { throw SyncError.invalidBatch }
        let second = try await transport.send(final.outbox[0])
        try final.acknowledge(second)
        try storage.save(final)
        guard try storage.read(stream: receiver.stream)?.outbox.isEmpty == true else {
            throw SyncError.invalidBatch
        }
        print("Sequence 2 committed, including delete, and durable outbox drained")

        let instant = Date(timeIntervalSince1970: 1_792_290_720)
        let sample = Sample(id: UUID(), start: instant, end: instant, source: "synthetic-watch",
                            timeZone: TimeZone(identifier: "Europe/Moscow"), value: 60)
        guard let change = WireChange.put(.heartRate, sample),
              change.start?.hasSuffix("+03:00") == true else { throw SyncError.invalidBatch }
        try final.enqueue([change])
        try storage.save(final)
        let third = try await transport.send(final.outbox[0])
        try final.acknowledge(third)
        try storage.save(final)
        print("Sequence 3 committed with a generated RFC 3339 offset")
    }
}
