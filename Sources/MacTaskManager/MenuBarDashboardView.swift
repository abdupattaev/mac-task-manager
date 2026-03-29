import SwiftUI

struct MenuBarStatusView: View {
    @EnvironmentObject private var monitor: MonitorStore

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "waveform.path.ecg")
            Text("\(Int(monitor.performance.cpuUsagePercent.rounded()))/\(Int(monitor.performance.memoryUsagePercent.rounded()))")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .monospacedDigit()
        }
    }
}

struct MenuBarDashboardView: View {
    @EnvironmentObject private var monitor: MonitorStore

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Mac Task Manager")
                        .font(.headline)
                    Text("CPU, memory, network, and disk at a glance")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            if let app = monitor.hottestProcess {
                HStack(spacing: 10) {
                    if let icon = app.icon {
                        Image(nsImage: icon)
                            .resizable()
                            .frame(width: 24, height: 24)
                    } else {
                        Image(systemName: "app.fill")
                            .frame(width: 24, height: 24)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Highest usage: \(app.name)")
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                        Text("CPU \(TaskFormatter.cpu(app.cpuPercent)) • RAM \(TaskFormatter.bytes(app.memoryBytes))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                MenuBarMetricTile(
                    title: "CPU",
                    value: TaskFormatter.percent(monitor.performance.cpuUsagePercent),
                    subtitle: monitor.performance.cpuName,
                    accent: .blue,
                    history: monitor.cpuHistory,
                    chartType: .percent
                )
                MenuBarMetricTile(
                    title: "Memory",
                    value: "\(TaskFormatter.percent(monitor.performance.memoryUsagePercent)) • Swap \(TaskFormatter.percent(monitor.performance.swapUsagePercent))",
                    subtitle: "\(TaskFormatter.gigabytes(monitor.performance.usedMemoryBytes)) / \(TaskFormatter.gigabytes(monitor.performance.totalMemoryBytes))",
                    accent: .green,
                    history: monitor.memoryHistory,
                    chartType: .percent
                )
                MenuBarNetworkTile(
                    title: "Network",
                    download: TaskFormatter.rate(monitor.performance.bytesReceivedPerSecond),
                    upload: TaskFormatter.rate(monitor.performance.bytesSentPerSecond),
                    receiveHistory: monitor.networkReceiveHistory,
                    sendHistory: monitor.networkSendHistory
                )
                MenuBarMetricTile(
                    title: "Disk",
                    value: TaskFormatter.megabytesPerSecond(monitor.performance.diskBytesPerSecond),
                    subtitle: TaskFormatter.bytes(monitor.performance.totalDiskBytesTransferred),
                    accent: .purple,
                    history: monitor.diskHistory,
                    chartType: .throughput
                )
            }

            Divider()

            HStack {
                Button("Open Dashboard") {
                    NSApp.activate(ignoringOtherApps: true)
                    NSApp.sendAction(#selector(NSWindow.makeKeyAndOrderFront(_:)), to: nil, from: nil)
                }
                Spacer()
                Text("Updated \(monitor.lastUpdated?.formatted(date: .omitted, time: .shortened) ?? "--")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(width: 460)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.98, green: 0.99, blue: 1.0),
                    Color.white,
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }
}

private struct MenuBarMetricTile: View {
    enum ChartType {
        case percent
        case throughput
    }

    let title: String
    let value: String
    let subtitle: String
    let accent: Color
    let history: [MetricPoint]
    let chartType: ChartType

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
            Text(value)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            SingleSeriesChart(history: history, accent: accent, yDomain: 0...upperBound)
                .frame(height: 82)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(accent.opacity(0.10))
        )
    }

    private var upperBound: Double {
        switch chartType {
        case .percent:
            return 100
        case .throughput:
            return max((history.map(\.value).max() ?? 1) * 1.2, 1)
        }
    }
}

private struct MenuBarNetworkTile: View {
    let title: String
    let download: String
    let upload: String
    let receiveHistory: [MetricPoint]
    let sendHistory: [MetricPoint]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
            Text("D \(download)")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .monospacedDigit()
            Text("U \(upload)")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            DualSeriesChart(
                primaryHistory: receiveHistory,
                secondaryHistory: sendHistory,
                primaryColor: .orange,
                secondaryColor: .pink,
                primaryLabel: "Download",
                secondaryLabel: "Upload",
                yDomainUpperBound: max((receiveHistory.map(\.value) + sendHistory.map(\.value)).max() ?? 1, 1) * 1.2
            )
            .frame(height: 82)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.orange.opacity(0.10))
        )
    }
}
