import AVFoundation
import SwiftUI
import VisionKit

struct ConnectView: View {
    let sync: HealthSync
    let onPreview: () -> Void

    @State private var showScanner = false
    @State private var showManual = false
    @State private var attempt: Task<Void, Never>?
    @State private var destination: String?
    @State private var failure: String?
    @State private var cameraDenied = false

    var body: some View {
        OctopusScreen {
            SetupSteps(current: 1)
            OctopusHero(title: "Connect your Mac",
                        detail: "Octopus sends your records straight to it over local Wi-Fi.",
                        artwork: "OctopusPrivacy")
            OctopusCard {
                VStack(alignment: .leading, spacing: 16) {
                    step(1, "On your Mac, open") {
                        Text(verbatim: "indexit.localhost:17840")
                            .font(.footnote.monospaced())
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .accessibilityIdentifier("mac-dashboard-address")
                    }
                    step(2, "Go to **Apple → Apple Health** and choose **Start receiver and show QR**")
                    step(3, "Scan the code with this iPhone")
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Button("Can’t scan the code?") { showManual = true }
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("connect-manually")
                Button("Look at your data on this iPhone first", action: onPreview)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("open-preview")
            }
            .font(.subheadline)
            .multilineTextAlignment(.leading)
        } bar: {
            if let failure {
                OctopusStatus(title: failure, icon: "exclamationmark.circle", attention: true)
                    .accessibilityIdentifier("connect-failure")
                if cameraDenied, let settings = URL(string: UIApplication.openSettingsURLString) {
                    Link("Open Settings", destination: settings).font(.subheadline.weight(.semibold))
                }
            }
            if attempt != nil {
                ProgressView("Connecting to \(destination ?? "your Mac")…")
                    .privacySensitive()
                Button("Cancel") { attempt?.cancel() }
                    .buttonStyle(OctopusPrimaryButton())
            } else {
                Button(action: scan) { Label("Scan QR code", systemImage: "qrcode.viewfinder") }
                    .buttonStyle(OctopusPrimaryButton())
                    .accessibilityIdentifier("main-action")
            }
        }
        .sheet(isPresented: $showScanner) {
            NavigationStack {
                QRScanner { value in
                    showScanner = false
                    connect(value)
                } onFailure: {
                    showScanner = false
                    failure = "Could not start the camera. Try again or connect without scanning."
                }
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle("Scan the code on your Mac")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { showScanner = false }
                    }
                }
            }
        }
        .sheet(isPresented: $showManual) {
            ManualConnectView { value in
                showManual = false
                connect(value)
            }
        }
        .onDisappear { attempt?.cancel() }
    }

    private func step(_ number: Int, _ text: LocalizedStringKey,
                      @ViewBuilder detail: () -> some View = { EmptyView() }) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: "\(number).circle.fill")
                .foregroundStyle(OctopusPalette.accent)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(text).fixedSize(horizontal: false, vertical: true)
                detail()
            }
        }
    }

    private func scan() {
        failure = nil
        cameraDenied = false
        #if OCTOPUS_UI_SMOKE
        connect(SmokeFixture.invitation)
        #else
        Task {
            guard DataScannerViewController.isSupported else {
                failure = "This iPhone cannot scan the code. Connect without scanning."
                return
            }
            guard await AVCaptureDevice.requestAccess(for: .video) else {
                failure = "Allow the camera for Octopus in Settings, then scan again."
                cameraDenied = true
                return
            }
            guard DataScannerViewController.isAvailable else {
                failure = "The camera is unavailable. Try again or connect without scanning."
                return
            }
            showScanner = true
        }
        #endif
    }

    /// Scanning is the consent to connect. Health records leave the iPhone only with Export.
    private func connect(_ code: String) {
        failure = nil
        let invitation: PairingInvitation
        do {
            invitation = try JSONDecoder().decode(PairingInvitation.self, from: Data(code.utf8))
            destination = try invitation.validatedOrigin().host(percentEncoded: false)
        } catch {
            failure = "This is not an indexit code. Scan the one shown under Apple Health on your Mac."
            return
        }
        attempt = Task {
            defer { attempt = nil }
            do {
                try await sync.pair(invitation)
            } catch {
                guard !Task.isCancelled else { return }
                failure = PairingError(summarizing: error).errorDescription
            }
        }
    }
}

private struct ManualConnectView: View {
    let onCode: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    PasteButton(payloadType: String.self) { values in
                        if let value = values.first { onCode(value) }
                    }
                } header: {
                    Text("Paste an invitation")
                } footer: {
                    Text("Copy the private invitation JSON on your Mac and paste it here. It works once.")
                }
                Section {
                    Text(verbatim: "indexit apple health receive --listen 192.168.1.20:17844 --pair")
                        .font(.footnote.monospaced())
                        .textSelection(.enabled)
                } header: {
                    Text("Start the receiver from Terminal")
                } footer: {
                    Text("Replace the example with your Mac’s local address. The command shows a QR code.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(OctopusPalette.canvas)
            .navigationTitle("Connect without scanning")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct QRScanner: UIViewControllerRepresentable {
    let onScan: (String) -> Void
    let onFailure: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onScan: onScan) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])],
                                                recognizesMultipleItems: false,
                                                isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        do { try scanner.startScanning() }
        catch { Task { @MainActor in onFailure() } }
        return scanner
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {}

    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) {
        controller.stopScanning()
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onScan: (String) -> Void

        init(onScan: @escaping (String) -> Void) {
            self.onScan = onScan
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem],
                         allItems: [RecognizedItem]) {
            for item in addedItems {
                if case .barcode(let barcode) = item, let payload = barcode.payloadStringValue {
                    dataScanner.stopScanning()
                    onScan(payload)
                    return
                }
            }
        }
    }
}
