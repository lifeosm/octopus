import SwiftUI

/// Details of the connection. The export screen does not need them for everyday use.
struct MacView: View {
    let sync: HealthSync
    let plan: ExportPlan
    let onExport: () -> Void
    @State private var confirmDisconnect = false

    var body: some View {
        Form {
            Group {
                if let receiver = sync.receiver {
                    Section {
                        row("Address", receiver.address, id: "mac-address").privacySensitive()
                        if let last = sync.lastAcknowledged {
                            row("Last received", last.formatted(date: .abbreviated, time: .shortened), id: "mac-last-receipt")
                        }
                        if sync.pending > 0 { row("Packets waiting", sync.pending.formatted(), id: "mac-queue") }
                    } footer: {
                    #if OCTOPUS_BACKGROUND_SYNC
                        Text("New records follow when Octopus is open and when iOS delivers updates. The receiver on your Mac must be running.")
                    #else
                        Text("New records follow when Octopus is open. The receiver on your Mac must be running.")
                    #endif
                    }
                    Section("Security") {
                        row("Transport", "Local HTTPS", id: "mac-transport")
                        DisclosureGroup("Certificate fingerprint") {
                            Text(receiver.fingerprint.replacingOccurrences(of: "(.{16})(?=.)", with: "$1 ", options: .regularExpression))
                                .font(.footnote.monospaced())
                                .textSelection(.enabled)
                                .accessibilityIdentifier("certificate-sha256")
                        }
                    }
                    Section {
                        if let settings = URL(string: UIApplication.openSettingsURLString) {
                            Link(destination: settings) { Text("Local Network access") }
                        }
                        Button("Read Apple Health again") {
                            sync.export(plan, rescan: true)
                            onExport()
                        }
                        .disabled(!plan.isReady)
                    } header: {
                        Text("If something is missing")
                    } footer: {
                        Text("Octopus compares every record again and sends only the differences.")
                    }
                    Section {
                        Button("Disconnect Mac", role: .destructive) { confirmDisconnect = true }
                            .accessibilityIdentifier("disconnect-mac")
                    } footer: {
                        Text("Your metrics and period stay selected for the next connection.")
                    }
                }
            }
            .listRowBackground(OctopusPalette.surface)
        }
        .scrollContentBackground(.hidden)
        .background(OctopusPalette.canvas)
        .navigationTitle("Mac")
        .navigationBarTitleDisplayMode(.inline)
        .disconnectConfirmation(isPresented: $confirmDisconnect, sync: sync)
    }

    private func row(_ title: String, _ value: String, id: String) -> some View {
        LabeledContent(title, value: value)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityValue(value)
            .accessibilityIdentifier(id)
    }
}

/// Shown when a saved connection cannot be read.
struct RecoveryView: View {
    let sync: HealthSync
    @State private var confirmDisconnect = false

    var body: some View {
        OctopusScreen {
            OctopusHero(title: sync.missingState ? "Export history is missing" : "Unlock this iPhone",
                        detail: sync.missingState
                        ? "Octopus can’t continue this connection without it. Connect your Mac again to start a new export."
                        : "Octopus could not read the saved connection to your Mac.",
                        artwork: "OctopusPrivacy")
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("recovery")
            if sync.missingState {
                Text("Records already on your Mac stay there.")
                    .font(.subheadline).foregroundStyle(OctopusPalette.muted)
            }
        } bar: {
            if sync.missingState {
                Button("Try again", action: reload).frame(minHeight: 44)
                Button("Connect again") { confirmDisconnect = true }
                    .buttonStyle(OctopusPrimaryButton())
                    .accessibilityIdentifier("main-action")
            } else {
                Button("Try again", action: reload)
                    .buttonStyle(OctopusPrimaryButton())
                    .accessibilityIdentifier("main-action")
            }
        }
        .disconnectConfirmation(isPresented: $confirmDisconnect, sync: sync)
    }

    private func reload() {
        Task {
            await sync.load()
            if sync.isForeground { await sync.refresh() }
        }
    }
}

private extension View {
    func disconnectConfirmation(isPresented: Binding<Bool>, sync: HealthSync) -> some View {
        alert("Disconnect this Mac?", isPresented: isPresented) {
            Button("Disconnect Mac", role: .destructive) { Task { await sync.disconnect() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Unsent records are dropped from the queue and stay in Apple Health. Records on your Mac stay there. To revoke access, use indexit.")
        }
    }
}
