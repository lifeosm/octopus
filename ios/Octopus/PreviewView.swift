import Charts
import SwiftUI

/// Keeps the last result while the owner opens a night and comes back.
@MainActor
@Observable
final class HistoryPreview {
    private(set) var scan = HistoryScan()
    private(set) var scanning = false
    private var scanned: ExportPlan?

    func update(_ plan: ExportPlan, source: any HistorySource) async {
        guard plan.isReady, scanned?.matches(plan) != true else { return }
        scanned = nil
        scanning = true
        // A replaced scan can still be finishing. It keeps writing to its own result.
        let scan = HistoryScan()
        self.scan = scan
        await scan.run(plan.metrics, source: source, depth: plan.depth, customDate: plan.date)
        guard !Task.isCancelled else { return }
        scanning = false
        if scan.message == nil { scanned = plan }
    }
}

/// Reads the current choice on this iPhone. Opening the screen starts it.
struct PreviewView: View {
    @Binding var plan: ExportPlan
    let preview: HistoryPreview
    let source: any HistorySource

    private var scan: HistoryScan { preview.scan }

    var body: some View {
        OctopusScreen {
            OctopusCard { PeriodPicker(plan: $plan) }
            if let message = scan.message, !preview.scanning {
                OctopusStatus(title: message, icon: "info.circle", attention: true)
            }
            if !preview.scanning { results }
        } bar: {
            if preview.scanning {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Reading Apple Health…").font(.subheadline.weight(.semibold))
                    if scan.total > 0 {
                        ProgressView(value: Double(scan.completed), total: Double(scan.total))
                    } else {
                        ProgressView().progressViewStyle(.linear)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("preview-progress")
            }
        }
        .navigationTitle("On this iPhone")
        .task(id: plan) { await preview.update(plan, source: source) }
    }

    @ViewBuilder
    private var results: some View {
        ForEach(Metric.allCases) { metric in
            if let outcome = scan.outcomes[metric] {
                OctopusCard {
                    VStack(alignment: .leading, spacing: 10) {
                        switch outcome {
                        case .failed(let message):
                            Text(metric.title).font(.headline)
                            OctopusStatus(title: message, icon: "exclamationmark.circle", attention: true)
                        case .coverage(let coverage):
                            CoverageDetail(metric: metric, coverage: coverage)
                        }
                    }
                }
            }
        }
        if !scan.nights.isEmpty {
            Text("Nights").font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
            LazyVStack(spacing: 8) {
                ForEach(scan.nights) { night in
                    NavigationLink(value: OctopusRoute.night(night.id)) {
                        OctopusCard {
                            OctopusLinkRow(title: night.range.upperBound.formatted(wakeFormat(for: night)),
                                           value: "Asleep for \(Duration.seconds(night.asleep).formatted(.units(allowed: [.hours, .minutes])))",
                                           icon: "moon.stars")
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct CoverageDetail: View {
    let metric: Metric
    let coverage: Coverage

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(metric.title).font(.headline)
            Spacer()
            Text(amount).font(.subheadline).foregroundStyle(OctopusPalette.muted).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("coverage-\(metric.rawValue)")
        if let first = coverage.first, let last = coverage.last {
            if coverage.months.count > 2 {
                Chart(coverage.months) { month in
                    BarMark(x: .value("Month", month.id, unit: .month), y: .value("Records", month.count))
                        .foregroundStyle(OctopusPalette.cool)
                }
                .chartYAxis(.hidden)
                .frame(height: 64)
                .accessibilityLabel("Records by month")
            }
            Text("\(first.formatted(date: .abbreviated, time: .omitted)) – \(last.formatted(date: .abbreviated, time: .omitted))")
                .font(.footnote).foregroundStyle(OctopusPalette.muted)
        } else {
            Text("No visible records. There may be none in this period, or iOS may hide them.")
                .font(.footnote).foregroundStyle(OctopusPalette.muted)
        }
        if let limit = coverage.limitedFrom {
            OctopusStatus(title: "iOS shares records from \(limit.formatted(date: .abbreviated, time: .omitted))",
                          icon: "lock", attention: true)
        }
    }

    private var amount: String {
        if let nights = coverage.nightCount { return nights == 1 ? "1 night" : "\(nights.formatted()) nights" }
        return coverage.count == 1 ? "1 record" : "\(coverage.count.formatted()) records"
    }
}

private func wakeFormat(for night: Night) -> Date.FormatStyle {
    Date.FormatStyle(date: .abbreviated, time: .shortened, timeZone: night.wakeTimeZone ?? .current)
}

struct NightDetail: View {
    let night: Night
    let vitals: [Metric: [Sample]]

    var body: some View {
        List {
            Section("Sleep stages") {
                if let zone = night.wakeTimeZone {
                    Text("Time zone: \(zone.identifier)").font(.footnote)
                } else {
                    Text("Historical time zone unknown. Times use the current time zone.").font(.footnote)
                }
                Chart(night.stages) { sample in
                    if let stage = sample.stage {
                        BarMark(xStart: .value("Start", max(sample.start, night.range.lowerBound)),
                                xEnd: .value("End", min(sample.end, night.range.upperBound)),
                                y: .value("Stage", stage.rawValue))
                        .foregroundStyle(by: .value("Stage", stage.rawValue))
                    }
                }
                .chartYScale(domain: Stage.allCases.map(\.rawValue))
                .chartYAxis {
                    // Labels take their own column next to the band they name.
                    AxisMarks(preset: .extended, position: .leading, values: Stage.allCases.map(\.rawValue)) { mark in
                        AxisGridLine()
                        AxisValueLabel(anchor: .topTrailing) {
                            // Without a fixed height the label sits on the line above its band.
                            Text(mark.as(String.self) ?? "").frame(height: 32)
                        }
                    }
                }
                .chartXScale(domain: night.range.lowerBound...night.range.upperBound)
                .chartLegend(.hidden)
                .frame(height: 220)
                Text("Asleep for \(Duration.seconds(night.asleep).formatted(.units(allowed: [.hours, .minutes])))")
            }
            .listRowBackground(OctopusPalette.surface)
            Section("While you sleep") {
                ForEach(Metric.allCases.filter(\.isVital)) { metric in
                    let readings = (vitals[metric] ?? []).filter { $0.overlaps(night.range) }
                    VStack(alignment: .leading) {
                        Text(metric.title).font(.headline)
                        if readings.isEmpty {
                            Text("No visible readings").foregroundStyle(.secondary)
                        } else {
                            Chart(readings) { sample in
                                if let value = sample.value {
                                    PointMark(x: .value("Time", max(sample.start, night.range.lowerBound)),
                                              y: .value(metric.unit, value))
                                }
                            }
                            .chartXScale(domain: night.range.lowerBound...night.range.upperBound)
                            .chartYScale(domain: .automatic(includesZero: false))
                            .chartYAxisLabel(metric.unit)
                            .frame(height: 130)
                        }
                    }
                }
            }
            .listRowBackground(OctopusPalette.surface)
        }
        .scrollContentBackground(.hidden)
        .background(OctopusPalette.canvas)
        .navigationTitle("Night")
        .navigationBarTitleDisplayMode(.inline)
        .environment(\.timeZone, night.wakeTimeZone ?? .current)
    }
}
