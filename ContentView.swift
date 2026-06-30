import SwiftUI

struct ContentView: View {
    @EnvironmentObject var state: AppState
    @State private var showSettings = false

    var body: some View {
        HStack(spacing: 0) {
            // ── Main content ──
            ZStack {
                Color.black.ignoresSafeArea()
                switch state.mode {
                case .radar: RadarView()
                case .list:  ListView()
                case .stats: StatsView()
                }
            }
            .frame(minWidth: 420)

            // ── Detail panel (slides in when an aircraft is selected) ──
            if state.selectedID != nil {
                Divider()
                DetailPanel()
                    .frame(width: 260)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: state.selectedID)
        .toolbar {
            toolbarContent
        }
        .sheet(isPresented: $showSettings) {
            NavigationStack { SettingsView().environmentObject(state) }
        }
        .onAppear  { state.start() }
        .onDisappear { state.stop() }
    }

    // MARK: – Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        // App title + status – left
        ToolbarItem(placement: .navigation) {
            statusLabel
        }

        // Mode switcher – center
        ToolbarItem(placement: .principal) {
            Picker("Mode", selection: $state.mode) {
                Label("Radar", systemImage: "scope").tag(AppMode.radar)
                Label("List",  systemImage: "list.bullet").tag(AppMode.list)
                Label("Stats", systemImage: "chart.bar.fill").tag(AppMode.stats)
            }
            .pickerStyle(.segmented)
            .frame(width: 220)
        }

        // Refresh + settings – right
        ToolbarItemGroup(placement: .primaryAction) {
            if state.isFetching {
                ProgressView().controlSize(.small)
            } else {
                Button { state.triggerFetch() } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .help("Refresh now  ⌘R")
                .keyboardShortcut("r", modifiers: .command)
            }
            Button { showSettings.toggle() } label: {
                Image(systemName: "gear")
            }
            .help("Settings")
        }
    }

    private var statusLabel: some View {
        TimelineView(.periodic(from: .now, by: 5)) { _ in
            VStack(alignment: .leading, spacing: 1) {
                Text("FlightRadar").font(.headline).foregroundColor(AppColors.title)
                Text(subtitle).font(.caption2).foregroundColor(.secondary)
            }
        }
    }

    private var subtitle: String {
        if state.isFetching { return "Fetching…" }
        if let err = state.fetchError { return "Error: \(err)" }
        guard let d = state.lastFetchDate else { return "No data yet" }
        let secs = Int(Date().timeIntervalSince(d))
        let countStr = "\(state.flights.count) ac"
        if secs < 60  { return "Updated \(secs)s ago · \(countStr)" }
        if secs < 120 { return "Updated 1m ago · \(countStr)" }
        return "Updated \(secs / 60)m ago · \(countStr)"
    }
}

#Preview {
    ContentView()
        .environmentObject(AppState())
        .frame(width: 900, height: 600)
}
