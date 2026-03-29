import Charts
import SwiftUI

struct PerformanceView: View {
    @EnvironmentObject private var monitor: MonitorStore

    var body: some View {
        HStack(alignment: .top, spacing: 22) {
            metricSidebar
            detailPanel
        }
        .padding(24)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.95, green: 0.97, blue: 1.0),
                    Color(red: 0.99, green: 0.995, blue: 1.0),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }

    private var metricSidebar: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Performance")
                .font(.system(size: 30, weight: .bold, design: .rounded))

            ForEach(PerformanceMetricKind.allCases) { metric in
                Button {
                    monitor.selectedPerformanceMetric = metric
                } label: {
                    PerformanceSidebarCard(
                        metric: metric,
                        performance: monitor.performance,
                        history: history(for: metric),
                        isSelected: monitor.selectedPerformanceMetric == metric
                    )
                }
                .buttonStyle(.plain)
            }

            topAppPanel
            Spacer()
        }
        .frame(width: 320)
    }

    private var detailPanel: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                Text(monitor.selectedPerformanceMetric.rawValue)
                    .font(.system(size: 34, weight: .medium, design: .rounded))
                Spacer()
                Text(detailHeaderText)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.trailing)
            }

            chartCard
            statsCard
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var topAppPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Highest Usage App")
                .font(.headline)

            if let app = monitor.hottestProcess {
                HStack(spacing: 12) {
                    if let icon = app.icon {
                        Image(nsImage: icon)
                            .resizable()
                            .frame(width: 26, height: 26)
                    } else {
                        Image(systemName: "app.fill")
                            .frame(width: 26, height: 26)
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(app.name)
                            .font(.headline)
                            .lineLimit(1)
                        Text("CPU \(TaskFormatter.cpu(app.cpuPercent)) • RAM \(TaskFormatter.bytes(app.memoryBytes))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            } else {
                Text("Waiting for process data")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(TaskPanelBackground())
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(chartUpperLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(chartUpperRightLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            metricChart
                .frame(height: 320)

            HStack {
                Text("60 seconds")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("Now")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(22)
        .background(TaskPanelBackground())
    }

    @ViewBuilder
    private var metricChart: some View {
        switch monitor.selectedPerformanceMetric {
        case .cpu:
            SingleSeriesChart(
                history: monitor.cpuHistory,
                accent: .blue,
                yDomain: 0...100
            )
        case .memory:
            SingleSeriesChart(
                history: monitor.memoryHistory,
                accent: .green,
                yDomain: 0...100
            )
        case .network:
            DualSeriesChart(
                primaryHistory: monitor.networkReceiveHistory,
                secondaryHistory: monitor.networkSendHistory,
                primaryColor: .orange,
                secondaryColor: .pink,
                primaryLabel: "Download",
                secondaryLabel: "Upload",
                yDomainUpperBound: maxNetworkValue
            )
        case .disk:
            SingleSeriesChart(
                history: monitor.diskHistory,
                accent: .purple,
                yDomain: 0...maxDiskValue
            )
        }
    }

    private var statsCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            switch monitor.selectedPerformanceMetric {
            case .cpu:
                statsGrid(columns: 3) {
                    statItem(title: "Utilization", value: TaskFormatter.percent(monitor.performance.cpuUsagePercent))
                    statItem(title: "Base speed", value: TaskFormatter.hertz(monitor.performance.cpuBaseFrequencyHz))
                    statItem(title: "Processes", value: "\(monitor.performance.processCount)")
                    statItem(title: "Threads", value: "\(monitor.performance.threadCount)")
                    statItem(title: "Physical cores", value: "\(monitor.performance.physicalProcessorCount)")
                    statItem(title: "Logical processors", value: "\(monitor.performance.logicalProcessorCount)")
                    statItem(title: "Up time", value: TaskFormatter.uptime(monitor.performance.uptime))
                }
            case .memory:
                statsGrid(columns: 3) {
                    statItem(title: "In use", value: TaskFormatter.bytes(monitor.performance.usedMemoryBytes))
                    statItem(title: "Available", value: TaskFormatter.bytes(monitor.performance.availableMemoryBytes))
                    statItem(title: "Total", value: TaskFormatter.bytes(monitor.performance.totalMemoryBytes))
                    statItem(title: "Wired", value: TaskFormatter.bytes(monitor.performance.wiredMemoryBytes))
                    statItem(title: "Compressed", value: TaskFormatter.bytes(monitor.performance.compressedMemoryBytes))
                    statItem(title: "Swap used", value: TaskFormatter.bytes(monitor.performance.swapUsedBytes))
                    statItem(title: "Swap total", value: TaskFormatter.bytes(monitor.performance.swapTotalBytes))
                    statItem(title: "Usage", value: TaskFormatter.percent(monitor.performance.memoryUsagePercent))
                    statItem(title: "Swap usage", value: TaskFormatter.percent(monitor.performance.swapUsagePercent))
                }
            case .network:
                statsGrid(columns: 3) {
                    statItem(title: "Download", value: TaskFormatter.rate(monitor.performance.bytesReceivedPerSecond))
                    statItem(title: "Upload", value: TaskFormatter.rate(monitor.performance.bytesSentPerSecond))
                    statItem(title: "Total throughput", value: TaskFormatter.rate(monitor.performance.bytesReceivedPerSecond + monitor.performance.bytesSentPerSecond))
                    statItem(title: "Total received", value: TaskFormatter.bytes(monitor.performance.totalBytesReceived))
                    statItem(title: "Total sent", value: TaskFormatter.bytes(monitor.performance.totalBytesSent))
                    statItem(title: "Monitored processes", value: "\(monitor.performance.processCount)")
                }
            case .disk:
                statsGrid(columns: 3) {
                    statItem(title: "Throughput", value: TaskFormatter.megabytesPerSecond(monitor.performance.diskBytesPerSecond))
                    statItem(title: "Total transferred", value: TaskFormatter.bytes(monitor.performance.totalDiskBytesTransferred))
                    statItem(title: "Observed interval", value: "60 seconds")
                }
            }
        }
        .padding(22)
        .background(TaskPanelBackground())
    }

    private var detailHeaderText: String {
        switch monitor.selectedPerformanceMetric {
        case .cpu:
            return monitor.performance.cpuName
        case .memory:
            return "\(TaskFormatter.gigabytes(monitor.performance.totalMemoryBytes)) installed"
        case .network:
            return "Download and upload throughput"
        case .disk:
            return "Storage throughput"
        }
    }

    private var chartUpperLabel: String {
        switch monitor.selectedPerformanceMetric {
        case .cpu:
            return "% Utilization"
        case .memory:
            return "% Memory in use"
        case .network:
            return "MB/s"
        case .disk:
            return "Disk throughput"
        }
    }

    private var chartUpperRightLabel: String {
        switch monitor.selectedPerformanceMetric {
        case .cpu, .memory:
            return "100%"
        case .network:
            return TaskFormatter.megabytesPerSecond(maxNetworkValue)
        case .disk:
            return TaskFormatter.megabytesPerSecond(maxDiskValue)
        }
    }

    private func history(for metric: PerformanceMetricKind) -> [MetricPoint] {
        switch metric {
        case .cpu:
            return monitor.cpuHistory
        case .memory:
            return monitor.memoryHistory
        case .network:
            return monitor.networkCombinedHistory
        case .disk:
            return monitor.diskHistory
        }
    }

    private var maxNetworkValue: Double {
        let values = monitor.networkReceiveHistory.map(\.value) + monitor.networkSendHistory.map(\.value)
        return max((values.max() ?? 1) * 1.2, 1)
    }

    private var maxDiskValue: Double {
        max((monitor.diskHistory.map(\.value).max() ?? 1) * 1.2, 1)
    }

    private func statsGrid(columns: Int, @ViewBuilder content: () -> some View) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 18), count: columns), alignment: .leading, spacing: 18) {
            content()
        }
    }

    private func statItem(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct PerformanceSidebarCard: View {
    let metric: PerformanceMetricKind
    let performance: PerformanceSnapshot
    let history: [MetricPoint]
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white)
                    .frame(width: 80, height: 60)
                SingleSeriesChart(
                    history: history,
                    accent: accentColor,
                    yDomain: 0...chartMaximum
                )
                .frame(width: 70, height: 46)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(metric.rawValue)
                    .font(.headline)
                Text(primaryValue)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(secondaryValue)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(isSelected ? accentColor.opacity(0.12) : Color.white.opacity(0.88))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(isSelected ? accentColor.opacity(0.45) : Color.black.opacity(0.06), lineWidth: 1)
        )
        .shadow(color: .black.opacity(isSelected ? 0.06 : 0.03), radius: 14, x: 0, y: 6)
    }

    private var primaryValue: String {
        switch metric {
        case .cpu:
            return TaskFormatter.percent(performance.cpuUsagePercent)
        case .memory:
            return "\(TaskFormatter.gigabytes(performance.usedMemoryBytes)) / \(TaskFormatter.gigabytes(performance.totalMemoryBytes))"
        case .network:
            return "D \(TaskFormatter.rate(performance.bytesReceivedPerSecond))"
        case .disk:
            return TaskFormatter.megabytesPerSecond(performance.diskBytesPerSecond)
        }
    }

    private var secondaryValue: String {
        switch metric {
        case .cpu:
            return TaskFormatter.hertz(performance.cpuBaseFrequencyHz)
        case .memory:
            return "Swap \(TaskFormatter.percent(performance.swapUsagePercent))"
        case .network:
            return "U \(TaskFormatter.rate(performance.bytesSentPerSecond))"
        case .disk:
            return TaskFormatter.bytes(performance.totalDiskBytesTransferred)
        }
    }

    private var accentColor: Color {
        switch metric {
        case .cpu:
            return .blue
        case .memory:
            return .green
        case .network:
            return .orange
        case .disk:
            return .purple
        }
    }

    private var chartMaximum: Double {
        switch metric {
        case .cpu, .memory:
            return 100
        case .network, .disk:
            return max(history.map(\.value).max() ?? 1, 1)
        }
    }
}

struct SingleSeriesChart: View {
    let history: [MetricPoint]
    let accent: Color
    let yDomain: ClosedRange<Double>

    var body: some View {
        Chart(history) { point in
            AreaMark(
                x: .value("Time", point.timestamp),
                y: .value("Value", point.value)
            )
            .foregroundStyle(accent.opacity(0.18))

            LineMark(
                x: .value("Time", point.timestamp),
                y: .value("Value", point.value)
            )
            .foregroundStyle(accent)
            .lineStyle(StrokeStyle(lineWidth: 2))
        }
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 5)) {
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.7))
                    .foregroundStyle(.gray.opacity(0.2))
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 7)) {
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.7))
                    .foregroundStyle(.gray.opacity(0.18))
            }
        }
        .chartLegend(.hidden)
        .chartYScale(domain: yDomain)
    }
}

struct DualSeriesChart: View {
    let primaryHistory: [MetricPoint]
    let secondaryHistory: [MetricPoint]
    let primaryColor: Color
    let secondaryColor: Color
    let primaryLabel: String
    let secondaryLabel: String
    let yDomainUpperBound: Double

    var body: some View {
        Chart {
            ForEach(primaryHistory) { point in
                AreaMark(
                    x: .value("Time", point.timestamp),
                    y: .value(primaryLabel, point.value)
                )
                .foregroundStyle(primaryColor.opacity(0.15))

                LineMark(
                    x: .value("Time", point.timestamp),
                    y: .value(primaryLabel, point.value)
                )
                .foregroundStyle(primaryColor)
                .lineStyle(StrokeStyle(lineWidth: 2))
            }

            ForEach(secondaryHistory) { point in
                LineMark(
                    x: .value("Time", point.timestamp),
                    y: .value(secondaryLabel, point.value)
                )
                .foregroundStyle(secondaryColor)
                .lineStyle(StrokeStyle(lineWidth: 2))
            }
        }
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 5)) {
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.7))
                    .foregroundStyle(.gray.opacity(0.2))
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 7)) {
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.7))
                    .foregroundStyle(.gray.opacity(0.18))
            }
        }
        .chartLegend(position: .top, alignment: .leading) {
            HStack(spacing: 18) {
                legendItem(color: primaryColor, label: primaryLabel)
                legendItem(color: secondaryColor, label: secondaryLabel)
            }
        }
        .chartYScale(domain: 0...yDomainUpperBound)
    }

    private func legendItem(color: Color, label: String) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
