import SwiftUI

/// The last step of the setup and the home screen afterwards.
struct ExportView: View {
    static let command = "indexit tui apple health --synced"

    let sync: HealthSync
    @Binding var plan: ExportPlan
    let open: (OctopusRoute) -> Void
    @State private var copied = false

    private var phase: HealthSync.Phase { sync.phase }
    private var isFirst: Bool { sync.exportedPlan == nil }
    private var changed: Bool { sync.exportedPlan.map { !$0.matches(plan) } ?? true }

    var body: some View {
        OctopusScreen {
            if isFirst { SetupSteps(current: 3) }
            OctopusHero(title: summary.title, detail: summary.detail, artwork: summary.artwork)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("export-status")
            choices
            if phase == .done && !changed { nextStep }
            if phase == .empty { OctopusCard { HealthAccessHelp() } }
            limits
            if phase == .done && !changed { result }
            Button { open(.preview) } label: {
                OctopusCard {
                    OctopusLinkRow(title: "Preview on this iPhone", value: "See coverage by month and your nights",
                                   icon: "chart.bar.xaxis")
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("open-preview")
        } bar: {
            actions
        }
        .sensoryFeedback(trigger: phase) { old, new in
            guard case .exporting = old else { return nil }
            return switch new {
            case .done: .success
            case .problem: .error
            default: nil
            }
        }
    }

    // MARK: Choice

    private var choices: some View {
        OctopusCard {
            VStack(alignment: .leading, spacing: 12) {
                Button { open(.metrics) } label: {
                    OctopusLinkRow(title: "Metrics", value: metricSummary, icon: "checklist")
                }
                .accessibilityIdentifier("open-metrics")
                Divider()
                PeriodPicker(plan: $plan)
                if changed && !isFirst {
                    Text(sync.pending > 0
                         ? "Records already queued go first. What is on your Mac stays there."
                         : "What is already on your Mac stays there.")
                        .font(.footnote).foregroundStyle(OctopusPalette.muted)
                }
                Divider()
                Button { open(.mac) } label: {
                    OctopusLinkRow(title: "Mac", value: sync.receiver?.address ?? "", icon: "laptopcomputer")
                }
                .privacySensitive()
                .accessibilityIdentifier("open-mac")
            }
            .buttonStyle(.plain)
        }
    }

    private var metricSummary: String {
        if plan.selectsAll { return "All \(Metric.allCases.count)" }
        let names = Metric.allCases.filter(plan.metrics.contains).map(\.title)
        guard names.count > 3 else { return names.isEmpty ? "None selected" : names.joined(separator: ", ") }
        return "\(names.prefix(2).joined(separator: ", ")) and \(names.count - 2) more"
    }

    // MARK: Status

    private var summary: (title: String, detail: String, artwork: String) {
        switch phase {
        case .ready:
            ("Ready to export", "If Apple Health asks for access, choose Select All and All Recorded Data, so any period works.", "OctopusHealth")
        case .exporting:
            ("Exporting", exportingDetail, "OctopusExplore")
        case .done where changed:
            ("Ready to export", "Your new choice isn’t on the Mac yet.", "OctopusHealth")
        case .done:
            ("It’s on your Mac", doneDetail, "OctopusMascot")
        case .empty:
            ("Nothing to export", "No records are visible for this period. Try a longer one or check Health access.", "OctopusExplore")
        case .stopped where sync.stopped:
            ("Export paused", "Octopus will wait for you to continue. Records already sent stay on your Mac.", "OctopusHealth")
        case .stopped:
            ("Export not finished", "What was sent is on your Mac. Export continues from there.", "OctopusHealth")
        case .problem(.macUnreachable):
            ("Can’t reach your Mac", "On your Mac, open indexit → Apple → Apple Health and start the receiver. Keep both devices on the same Wi-Fi.", "OctopusPrivacy")
        case .problem(.pairingRejected):
            ("Your Mac needs a new code", "It no longer accepts this connection. Your metrics and period stay selected.", "OctopusPrivacy")
        case .problem(.health):
            ("Can’t read Apple Health", "Unlock this iPhone and try again.", "OctopusHealth")
        case .problem(.pauseNotSaved):
            ("Couldn’t save the pause", "The export stopped for this session. Save the pause before closing Octopus.", "OctopusHealth")
        case .problem(.other(let message)):
            ("Export stopped", message, "OctopusHealth")
        }
    }

    private var exportingDetail: String {
        let hint = "Keep Octopus open. You can still change the period or metrics."
        guard let plan = sync.exportingPlan else { return hint }
        let metrics = plan.metrics.count == 1 ? "1 metric" : "\(plan.metrics.count) metrics"
        return "\(metrics), \(plan.periodSummary). \(hint)"
    }

    private var doneDetail: String {
        let result = sync.sentInExport > 0 ? "Sent \(sync.sentInExport.formatted()) changes." : "Everything is up to date."
        #if OCTOPUS_BACKGROUND_SYNC
        return "\(result) New records follow on their own."
        #else
        return "\(result) New records follow while Octopus is open."
        #endif
    }

    private var nextStep: some View {
        OctopusCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Next, analyze on your Mac").font(.headline).accessibilityAddTraits(.isHeader)
                Text(verbatim: Self.command)
                    .font(.footnote.monospaced())
                    .textSelection(.enabled)
                Button(copied ? "Copied" : "Copy command", systemImage: copied ? "checkmark" : "doc.on.doc") {
                    UIPasteboard.general.string = Self.command
                    copied = true
                }
                .font(.subheadline.weight(.semibold))
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
            }
        }
    }

    private var result: some View {
        OctopusCard {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("On your Mac").font(.headline).accessibilityAddTraits(.isHeader)
                    if let last = sync.lastAcknowledged {
                        Text("Received \(last.formatted(date: .abbreviated, time: .shortened))")
                            .font(.footnote).foregroundStyle(OctopusPalette.muted)
                    }
                }
                ForEach(Metric.allCases.filter { sync.exportedPlan?.metrics.contains($0) == true }) { metric in
                    let count = (sync.recordCounts[metric] ?? 0).formatted()
                    LabeledContent(metric.title, value: count)
                        .font(.subheadline)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(metric.title)
                        .accessibilityValue("\(count) records")
                        .accessibilityIdentifier("sent-\(metric.rawValue)")
                }
            }
        }
    }

    @ViewBuilder
    private var limits: some View {
        if !sync.limitedMetrics.isEmpty && !changed {
            OctopusCard {
                VStack(alignment: .leading, spacing: 10) {
                    OctopusStatus(title: "History limited by iOS", icon: "lock", attention: true)
                    ForEach(sync.limitedMetrics) { metric in
                        if let limit = sync.accessLimits[metric] {
                            LabeledContent(metric.title, value: "from \(limit.formatted(date: .abbreviated, time: .omitted))")
                                .font(.subheadline)
                        }
                    }
                    Text("To export more, open Health, tap your profile, then Apps → Octopus. Export again after that.")
                        .font(.footnote).foregroundStyle(OctopusPalette.muted)
                }
            }
        }
    }

    // MARK: Main action

    @ViewBuilder
    private var actions: some View {
        if case .exporting(let progress) = phase {
            // Stop stays away from the place of the main button, so a double tap cannot cancel the export.
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(progress.title).font(.subheadline.weight(.semibold))
                        .accessibilityIdentifier("export-progress")
                    ProgressView(value: progress.fraction)
                }
                Button("Stop") { sync.stop() }
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .accessibilityIdentifier("stop-export")
            }
            .padding(14)
            .background(OctopusPalette.surface, in: .rect(cornerRadius: 26))
            .overlay { RoundedRectangle(cornerRadius: 26).strokeBorder(OctopusPalette.border) }
        } else if phase == .problem(.pauseNotSaved) {
            mainButton("Save pause") { sync.stop() }
        } else if !plan.isReady {
            mainButton("Choose metrics") { open(.metrics) }
        } else if phase == .problem(.pairingRejected) {
            mainButton("Connect again") { Task { await sync.disconnect() } }
        } else {
            mainButton(exportTitle) { sync.export(plan) }
        }
    }

    private var exportTitle: String {
        switch phase {
        case .problem: "Try again"
        case .stopped where !changed: "Continue export"
        case .done where !changed, .empty where !changed: "Check for new records"
        default: "Export to Mac"
        }
    }

    private func mainButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(OctopusPrimaryButton())
            .accessibilityIdentifier("main-action")
    }
}

/// One tap changes the period. It works before, during and after an export.
struct PeriodPicker: View {
    @Binding var plan: ExportPlan
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Period").accessibilityHidden(true)
            if typeSize.isAccessibilitySize {
                picker.pickerStyle(.menu)
            } else {
                picker.pickerStyle(.segmented)
            }
            if plan.depth == .custom {
                DatePicker("Start date", selection: $plan.date, in: ...Date.now, displayedComponents: .date)
                    .accessibilityIdentifier("period-start")
            }
            Text(range)
                .font(.footnote).foregroundStyle(OctopusPalette.muted)
                .accessibilityIdentifier("period-range")
        }
    }

    private var picker: some View {
        Picker("Period", selection: $plan.depth) {
            ForEach(HistoryDepth.allCases) { Text($0.title).tag($0) }
        }
        .labelsHidden()
        .accessibilityIdentifier("period")
    }

    private var range: String {
        if plan.depth == .all { return "Everything iOS lets Octopus read" }
        return "\(plan.start().formatted(date: .abbreviated, time: .omitted)) – today"
    }
}

private extension ExportPlan {
    var periodSummary: String {
        switch depth {
        case .month, .year, .twoYears: "last \(depth.title)"
        case .all: "all history"
        case .custom: "since \(date.formatted(date: .abbreviated, time: .omitted))"
        }
    }
}

extension HealthSync.Progress {
    var title: String {
        switch self {
        case .preparing: "Preparing…"
        case .reading(let metric, let position, let total): "Reading \(metric.title) · \(position) of \(total)"
        case .sending(let position, let total): "Sending to your Mac · \(position) of \(total)"
        }
    }

    /// Reading takes the first half of the bar and sending takes the second.
    var fraction: Double {
        switch self {
        case .preparing: 0
        case .reading(_, let position, let total): 0.5 * Double(position - 1) / Double(max(total, 1))
        case .sending(let position, let total): 0.5 + 0.5 * Double(position - 1) / Double(max(total, 1))
        }
    }
}

extension Receiver {
    var address: String {
        let value = origin.absoluteString
        return value.hasPrefix("https://") ? String(value.dropFirst("https://".count)) : value
    }
}
