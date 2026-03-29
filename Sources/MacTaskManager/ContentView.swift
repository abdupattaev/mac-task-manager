import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var monitor: MonitorStore

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            detail
                .background(Color(nsColor: .windowBackgroundColor))
                .toolbar {
                    ToolbarItem(placement: .principal) {
                        Text("Mac Task Manager")
                            .font(.headline)
                    }

                    ToolbarItemGroup(placement: .primaryAction) {
                        Button("Refresh") {
                            Task { await monitor.refresh() }
                        }

                        if monitor.selectedSection == .processes {
                            Button("Force Quit") {
                                monitor.terminateSelectedProcess()
                            }
                            .disabled(monitor.selectedProcess == nil)
                        }
                    }
                }
        }
        .navigationSplitViewStyle(.balanced)
    }

    private var sidebar: some View {
        List(TaskManagerSection.allCases, selection: $monitor.selectedSection) { section in
            VStack(alignment: .leading, spacing: 4) {
                Label(section.rawValue, systemImage: iconName(for: section))
                    .font(.headline)
                Text(description(for: section))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 6)
            .tag(section)
        }
        .listStyle(.sidebar)
        .navigationSplitViewColumnWidth(min: 220, ideal: 240)
    }

    @ViewBuilder
    private var detail: some View {
        switch monitor.selectedSection {
        case .processes:
            ProcessesView()
        case .performance:
            PerformanceView()
        }
    }

    private func iconName(for section: TaskManagerSection) -> String {
        switch section {
        case .processes:
            return "list.bullet.rectangle.portrait"
        case .performance:
            return "waveform.path.ecg.rectangle"
        }
    }

    private func description(for section: TaskManagerSection) -> String {
        switch section {
        case .processes:
            return "Live app usage, sorting, and quick process control"
        case .performance:
            return "60-second CPU, memory, and network performance graphs"
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var monitor: MonitorStore
    @AppStorage("showMenuBarExtra") private var showMenuBarExtra = true

    var body: some View {
        Form {
            Picker("Refresh Interval", selection: $monitor.sampleInterval) {
                Text("0.5 seconds").tag(0.5)
                Text("1 second").tag(1.0)
                Text("2 seconds").tag(2.0)
            }
            .onChange(of: monitor.sampleInterval) { _, _ in
                monitor.startSampling()
            }

            Toggle("Show background processes by default", isOn: $monitor.showBackgroundProcesses)
            Toggle("Show menu bar monitor", isOn: $showMenuBarExtra)

            if let error = monitor.samplingError {
                Text(error)
                    .foregroundStyle(.red)
            }
        }
        .padding(24)
    }
}
