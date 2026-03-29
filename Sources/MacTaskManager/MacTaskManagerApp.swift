import SwiftUI

@main
struct MacTaskManagerApp: App {
    @StateObject private var monitor = MonitorStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(monitor)
                .frame(minWidth: 1120, minHeight: 720)
        }
        .defaultSize(width: 1240, height: 820)

        Settings {
            SettingsView()
                .environmentObject(monitor)
                .frame(width: 420, height: 220)
        }
    }
}
