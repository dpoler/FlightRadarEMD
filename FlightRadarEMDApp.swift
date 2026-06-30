import SwiftUI

@main
struct FlightRadarEMDApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(state)
                .frame(minWidth: 700, minHeight: 500)
        }
        .defaultSize(width: 1000, height: 650)
        .commands {
            CommandGroup(replacing: .newItem) {}   // hide "New Window" / "New Tab"
            CommandMenu("Radar") {
                Button("Radar View")   { state.mode = .radar } .keyboardShortcut("1")
                Button("List View")    { state.mode = .list  } .keyboardShortcut("2")
                Button("Stats View")   { state.mode = .stats } .keyboardShortcut("3")
                Divider()
                Button("Refresh Now")  { state.triggerFetch() } .keyboardShortcut("r")
            }
        }

        Settings {
            NavigationStack { SettingsView().environmentObject(state) }
                .frame(minWidth: 420, minHeight: 480)
        }
    }
}
