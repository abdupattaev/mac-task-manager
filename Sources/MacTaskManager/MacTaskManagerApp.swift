import SwiftUI

@main
struct MacTaskManagerApp: App {
    @StateObject private var monitor = MonitorStore()
    @AppStorage("showMenuBarExtra") private var showMenuBarExtra = true

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(monitor)
                .frame(minWidth: 1120, minHeight: 720)
        }
        .defaultSize(width: 1240, height: 820)

        MenuBarExtra(isInserted: $showMenuBarExtra) {
            MenuBarDashboardView()
                .environmentObject(monitor)
        } label: {
            MenuBarStatusView()
                .environmentObject(monitor)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environmentObject(monitor)
                .frame(width: 420, height: 220)
        }
    }
}
