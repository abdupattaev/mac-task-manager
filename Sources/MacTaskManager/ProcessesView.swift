import SwiftUI

struct ProcessesView: View {
    @EnvironmentObject private var monitor: MonitorStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                summaryStrip
                controls
                processTableCard

                if let process = monitor.selectedProcess {
                    selectedProcessPanel(process)
                }

                if let lastUpdated = monitor.lastUpdated {
                    Text("Last updated \(lastUpdated.formatted(date: .omitted, time: .standard))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(24)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Processes")
                .font(.system(size: 32, weight: .bold, design: .rounded))
            Text("\(monitor.visibleProcessCount) visible processes. Click a column header to sort by CPU, memory, or network activity.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var summaryStrip: some View {
        HStack(spacing: 16) {
            summaryCard(
                title: "Top CPU",
                value: monitor.topCPUProcess.map { "\($0.name) • \(TaskFormatter.cpu($0.cpuPercent))" } ?? "No data",
                detail: "Highest live CPU usage right now",
                tint: .blue
            )
            summaryCard(
                title: "Top Memory",
                value: monitor.topMemoryProcess.map { "\($0.name) • \(TaskFormatter.bytes($0.memoryBytes))" } ?? "No data",
                detail: "Largest RAM usage right now",
                tint: .green
            )
            summaryCard(
                title: "Top Network",
                value: monitor.topNetworkProcess.map { "\($0.name) • \(TaskFormatter.rate($0.networkActivityPerSecond))" } ?? "No data",
                detail: "Most active network process",
                tint: .orange
            )
            summaryCard(
                title: "Highest Usage App",
                value: monitor.hottestProcess.map { "\($0.name) • \(TaskFormatter.cpu($0.cpuPercent)) / \(TaskFormatter.bytes($0.memoryBytes))" } ?? "No data",
                detail: "The most demanding process right now",
                tint: .purple
            )
        }
    }

    private var controls: some View {
        HStack(spacing: 14) {
            TextField("Search by app name, bundle ID, or PID", text: $monitor.searchText)
                .textFieldStyle(.roundedBorder)

            Toggle("Show all processes", isOn: $monitor.showBackgroundProcesses)
                .toggleStyle(.switch)
        }
    }

    private var processTableCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Live Usage")
                    .font(.headline)
                Spacer()
                Text("Default sort: highest CPU first")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Table(
                monitor.filteredProcesses,
                selection: $monitor.selectedProcessID,
                sortOrder: $monitor.processSortOrder
            ) {
                TableColumn("App", value: \.name) { process in
                    HStack(spacing: 10) {
                        if let icon = process.icon {
                            Image(nsImage: icon)
                                .resizable()
                                .frame(width: 18, height: 18)
                        } else {
                            Image(systemName: process.isApp ? "app.fill" : "terminal")
                                .frame(width: 18, height: 18)
                                .foregroundStyle(.secondary)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(process.name)
                                .lineLimit(1)
                            Text(process.bundleIdentifier ?? "PID \(process.pid)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
                .width(min: 280, ideal: 360)

                TableColumn("CPU", value: \.cpuPercent) { process in
                    metricCell(value: TaskFormatter.cpu(process.cpuPercent), tint: .blue)
                }
                .width(min: 90, ideal: 100)

                TableColumn("Memory", value: \.memoryBytes) { process in
                    metricCell(value: TaskFormatter.bytes(process.memoryBytes), tint: .green)
                }
                .width(min: 110, ideal: 130)

                TableColumn("Network", value: \.networkActivityPerSecond) { process in
                    metricCell(value: TaskFormatter.rate(process.networkActivityPerSecond), tint: .orange)
                }
                .width(min: 110, ideal: 130)

                TableColumn("Threads", value: \.threadCount) { process in
                    Text(String(process.threadCount))
                        .monospacedDigit()
                }
                .width(min: 80, ideal: 90)

                TableColumn("PID", value: \.pid) { process in
                    Text(String(process.pid))
                        .monospacedDigit()
                }
                .width(min: 70, ideal: 80)
            }
            .frame(minHeight: 430)
            .tableStyle(.inset(alternatesRowBackgrounds: true))
        }
        .padding(18)
        .background(TaskPanelBackground())
    }

    @ViewBuilder
    private func selectedProcessPanel(_ process: ProcessSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                if let icon = process.icon {
                    Image(nsImage: icon)
                        .resizable()
                        .frame(width: 28, height: 28)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(process.name)
                        .font(.headline)
                    Text(process.path ?? process.bundleIdentifier ?? "PID \(process.pid)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 4), spacing: 16) {
                detailValue(title: "CPU", value: TaskFormatter.cpu(process.cpuPercent))
                detailValue(title: "Memory", value: TaskFormatter.bytes(process.memoryBytes))
                detailValue(title: "Receive", value: TaskFormatter.rate(process.bytesReceivedPerSecond))
                detailValue(title: "Send", value: TaskFormatter.rate(process.bytesSentPerSecond))
            }
        }
        .padding(18)
        .background(TaskPanelBackground())
    }

    private func summaryCard(title: String, value: String, detail: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 21, weight: .semibold, design: .rounded))
                .lineLimit(2)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(tint.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(tint.opacity(0.18), lineWidth: 1)
        )
    }

    private func metricCell(value: String, tint: Color) -> some View {
        Text(value)
            .monospacedDigit()
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(tint.opacity(0.10))
            )
    }

    private func detailValue(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 20, weight: .semibold, design: .rounded))
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct TaskPanelBackground: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 24, style: .continuous)
            .fill(Color.white.opacity(0.9))
            .shadow(color: .black.opacity(0.04), radius: 18, x: 0, y: 8)
    }
}
