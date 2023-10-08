import SwiftUI

struct MetricsView: View {
    @Binding var plan: ExportPlan
    /// The second step of the setup. Later the same screen opens from the export.
    let setup: Bool
    let onDone: () -> Void

    var body: some View {
        OctopusScreen {
            if setup { SetupSteps(current: 2) }
            VStack(alignment: .leading, spacing: 6) {
                Text("What do you want to export?")
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                Text("You can change this at any time.")
                    .font(.subheadline).foregroundStyle(OctopusPalette.muted)
            }
            ViewThatFits(in: .horizontal) {
                HStack { count; Spacer(); HStack(spacing: 10) { bulkActions } }
                VStack(alignment: .leading, spacing: 8) { count; HStack(spacing: 10) { bulkActions } }
                VStack(alignment: .leading, spacing: 8) { count; bulkActions }
            }
            .font(.subheadline.weight(.semibold))
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            group("Body", [.bodyMass])
            group("Sleep", [.sleepAnalysis])
            group("While you sleep", Metric.allCases.filter(\.isVital),
                  note: "Octopus finds your nights by Sleep, so these metrics need it.")
            HealthAccessHelp()
        } bar: {
            Button(action: onDone) {
                Text(!plan.isReady ? "Choose at least one metric" : setup ? "Continue" : "Done")
            }
            .buttonStyle(OctopusPrimaryButton())
            .disabled(!plan.isReady)
            .accessibilityIdentifier("metrics-done")
        }
        .navigationTitle(setup ? "Octopus" : "Metrics")
        .sensoryFeedback(.selection, trigger: plan.metrics)
    }

    private var count: some View {
        Text("\(plan.metrics.count) of \(Metric.allCases.count) selected")
            .monospacedDigit()
            .accessibilityIdentifier("metrics-count")
    }

    @ViewBuilder
    private var bulkActions: some View {
        Button("Select all") { plan.selectAll() }
            .disabled(plan.selectsAll)
        Button("Deselect all") { plan.clear() }
            .disabled(plan.metrics.isEmpty)
    }

    private func group(_ title: String, _ metrics: [Metric], note: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(metrics) { metric in
                    if metric != metrics.first { Divider().padding(.leading, 54) }
                    MetricRow(metric: metric, selected: Binding {
                        plan.metrics.contains(metric)
                    } set: {
                        plan.set(metric, selected: $0)
                    })
                }
            }
            .background(OctopusPalette.surface, in: .rect(cornerRadius: 22))
            .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(OctopusPalette.border) }
            if let note {
                Text(note).font(.footnote).foregroundStyle(OctopusPalette.muted)
            }
        }
    }
}

/// The whole row is the target.
private struct MetricRow: View {
    let metric: Metric
    @Binding var selected: Bool

    var body: some View {
        Button { selected.toggle() } label: {
            HStack(spacing: 14) {
                Image(systemName: metric.icon)
                    .foregroundStyle(OctopusPalette.cool)
                    .frame(width: 24)
                Text(metric.title)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? OctopusPalette.accent : OctopusPalette.muted)
                    .contentTransition(.symbolEffect(.replace))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(minHeight: 52)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(metric.title, isOn: $selected) }
    }
}

struct HealthAccessHelp: View {
    var body: some View {
        DisclosureGroup("A metric has no records?") {
            Text("iOS decides what Octopus can read. Open Health, tap your profile, then Apps → Octopus, and allow the metric. Export again to send its records.")
                .font(.footnote).foregroundStyle(OctopusPalette.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 6)
        }
        .font(.subheadline)
        .accessibilityIdentifier("health-access-help")
    }
}

private extension Metric {
    var icon: String {
        switch self {
        case .bodyMass: "scalemass"
        case .sleepAnalysis: "bed.double"
        case .heartRate: "heart"
        case .respiratoryRate: "lungs"
        case .oxygenSaturation: "drop"
        case .appleSleepingWristTemperature: "thermometer.medium"
        case .heartRateVariabilityRMSSD, .heartRateVariabilitySDNN: "waveform.path.ecg"
        }
    }
}
