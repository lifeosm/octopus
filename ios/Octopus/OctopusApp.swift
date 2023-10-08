import SwiftUI

@main
struct OctopusApp: App {
    var body: some Scene {
        WindowGroup {
            #if OCTOPUS_UI_SMOKE
            OctopusRoot(source: DemoHealthSource(), fixture: SmokeFixture())
            #else
            OctopusRoot(source: HealthSource())
            #endif
        }
    }
}

enum OctopusRoute: Hashable {
    case metrics, mac, preview, night(UUID)
}

/// Shows the one step that is next: connect the Mac, choose metrics, export.
struct OctopusRoot: View {
    private enum Stage { case loading, recovery, connect, metrics, export }

    let source: any HistorySource
    private let planStorage: ExportPlanStorage
    private let firstRoute: OctopusRoute?

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sync: HealthSync
    @State private var plan: ExportPlan
    @State private var choseMetrics: Bool
    @State private var path: [OctopusRoute] = []
    @State private var preview = HistoryPreview()
    // The first screen appears in place. Later steps slide in.
    @State private var settled = false

    #if OCTOPUS_UI_SMOKE
    init(source: any HistorySource, fixture: SmokeFixture) {
        let sync = HealthSync()
        sync.fixture = fixture
        self.source = source
        planStorage = ExportPlanStorage(defaults: nil)
        firstRoute = fixture.route
        _sync = State(initialValue: sync)
        _plan = State(initialValue: ExportPlan())
        _choseMetrics = State(initialValue: fixture.exported)
    }
    #else
    init(source: any HistorySource) {
        self.source = source
        planStorage = ExportPlanStorage()
        firstRoute = nil
        let saved = planStorage.read()
        _sync = State(initialValue: HealthSync())
        _plan = State(initialValue: saved ?? ExportPlan())
        _choseMetrics = State(initialValue: saved != nil)
    }
    #endif

    private var stage: Stage {
        if sync.loadFailed { return .recovery }
        if !sync.loaded { return .loading }
        if sync.receiver == nil { return .connect }
        return choseMetrics ? .export : .metrics
    }

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                OctopusPalette.canvas.ignoresSafeArea()
                step
                    .id(stage)
                    .transition(reduceMotion ? .opacity : .push(from: .trailing))
            }
            .animation(settled ? .easeInOut(duration: 0.3) : nil, value: stage)
            .navigationTitle("Octopus")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: OctopusRoute.self) { route in
                switch route {
                case .metrics:
                    MetricsView(plan: $plan, setup: false) { path.removeAll() }
                case .mac:
                    MacView(sync: sync, plan: plan) { path.removeAll() }
                case .preview:
                    PreviewView(plan: $plan, preview: preview, source: source)
                case .night(let id):
                    if let night = preview.scan.nights.first(where: { $0.id == id }) {
                        NightDetail(night: night, vitals: preview.scan.vitals)
                    }
                }
            }
        }
        .tint(OctopusPalette.accent)
        .sensoryFeedback(.success, trigger: sync.receiver?.stream) { _, stream in stream != nil }
        .task {
            sync.isForeground = scenePhase == .active
            await sync.load()
            if let exported = sync.exportedPlan, !choseMetrics {
                // A pairing made before the plan was saved separately.
                plan = exported
                choseMetrics = true
                planStorage.save(plan)
            }
            try? await Task.sleep(for: .milliseconds(300))
            settled = true
            if let firstRoute { path = [firstRoute] }
            if sync.isForeground { await sync.refresh() }
        }
        .onChange(of: scenePhase) { _, phase in
            sync.isForeground = phase == .active
            if sync.isForeground { Task { await sync.refresh() } }
        }
        .onChange(of: plan) { _, chosen in
            guard choseMetrics else { return }
            planStorage.save(chosen)
            // Changing the choice during an export continues with the new one.
            if sync.exporting && chosen.isReady { sync.export(chosen) }
        }
        .onChange(of: stage) { _, _ in path.removeAll() }
        .onChange(of: sync.exporting) { _, exporting in
            // HealthKit is unavailable while the iPhone is locked.
            UIApplication.shared.isIdleTimerDisabled = exporting
        }
    }

    @ViewBuilder
    private var step: some View {
        switch stage {
        case .loading:
            ProgressView("Loading…")
        case .recovery:
            RecoveryView(sync: sync)
        case .connect:
            ConnectView(sync: sync) { path.append(.preview) }
        case .metrics:
            MetricsView(plan: $plan, setup: true) {
                planStorage.save(plan)
                choseMetrics = true
            }
        case .export:
            ExportView(sync: sync, plan: $plan) { path.append($0) }
        }
    }
}
