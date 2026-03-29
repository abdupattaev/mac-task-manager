import Darwin
import Foundation
import SwiftUI

@MainActor
final class MonitorStore: ObservableObject {
    @Published var selectedSection: TaskManagerSection = .processes
    @Published var selectedPerformanceMetric: PerformanceMetricKind = .cpu
    @Published var processSnapshots: [ProcessSnapshot] = []
    @Published var performance = PerformanceSnapshot.empty
    @Published var selectedProcessID: ProcessSnapshot.ID?
    @Published var showBackgroundProcesses = false
    @Published var searchText = ""
    @Published var sampleInterval: TimeInterval = 1.0
    @Published var lastUpdated: Date?
    @Published var samplingError: String?
    @Published var processSortOrder: [KeyPathComparator<ProcessSnapshot>] = [
        KeyPathComparator(\.cpuPercent, order: .reverse),
        KeyPathComparator(\.memoryBytes, order: .reverse),
        KeyPathComparator(\.name, order: .forward),
    ]
    @Published var cpuHistory: [MetricPoint] = []
    @Published var memoryHistory: [MetricPoint] = []
    @Published var networkReceiveHistory: [MetricPoint] = []
    @Published var networkSendHistory: [MetricPoint] = []
    @Published var networkCombinedHistory: [MetricPoint] = []
    @Published var diskHistory: [MetricPoint] = []

    private let sampler = SystemSampler()
    private var refreshTask: Task<Void, Never>?

    init() {
        startSampling()
    }

    deinit {
        refreshTask?.cancel()
    }

    var filteredProcesses: [ProcessSnapshot] {
        let trimmedQuery = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let visibleProcesses = showBackgroundProcesses
            ? processSnapshots
            : processSnapshots.filter(\.isApp)

        let filtered = trimmedQuery.isEmpty
            ? visibleProcesses
            : visibleProcesses.filter { snapshot in
                snapshot.name.localizedCaseInsensitiveContains(trimmedQuery)
                || String(snapshot.pid).contains(trimmedQuery)
                || (snapshot.bundleIdentifier?.localizedCaseInsensitiveContains(trimmedQuery) ?? false)
            }

        return filtered.sorted(using: processSortOrder)
    }

    var selectedProcess: ProcessSnapshot? {
        guard let selectedProcessID else { return nil }
        return processSnapshots.first(where: { $0.id == selectedProcessID })
    }

    var visibleProcessCount: Int {
        filteredProcesses.count
    }

    var topCPUProcess: ProcessSnapshot? {
        filteredProcesses.max(by: { $0.cpuPercent < $1.cpuPercent })
    }

    var topMemoryProcess: ProcessSnapshot? {
        filteredProcesses.max(by: { $0.memoryBytes < $1.memoryBytes })
    }

    var topNetworkProcess: ProcessSnapshot? {
        filteredProcesses.max(by: { $0.networkActivityPerSecond < $1.networkActivityPerSecond })
    }

    var hottestProcess: ProcessSnapshot? {
        filteredProcesses.max { lhs, rhs in
            heatScore(for: lhs) < heatScore(for: rhs)
        }
    }

    func startSampling() {
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            guard let self else { return }

            while Task.isCancelled == false {
                await refresh()
                let sleepDuration = UInt64(max(sampleInterval, 0.5) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: sleepDuration)
            }
        }
    }

    func refresh() async {
        do {
            let result = try await sampler.sample(interval: sampleInterval)
            processSnapshots = result.processes
            performance = result.performance
            let now = Date()
            lastUpdated = now
            appendHistory(using: result.performance, at: now)
            samplingError = nil

            if let selectedProcessID,
               processSnapshots.contains(where: { $0.id == selectedProcessID }) == false {
                self.selectedProcessID = nil
            }
        } catch {
            samplingError = error.localizedDescription
        }
    }

    func terminateSelectedProcess() {
        guard let selectedProcess else { return }
        _ = kill(selectedProcess.pid, SIGTERM)
    }

    private func appendHistory(using snapshot: PerformanceSnapshot, at timestamp: Date) {
        let historyLimit = max(Int(60 / max(sampleInterval, 0.5)), 30)

        append(MetricPoint(timestamp: timestamp, value: snapshot.cpuUsagePercent), to: &cpuHistory, limit: historyLimit)
        append(MetricPoint(timestamp: timestamp, value: snapshot.memoryUsagePercent), to: &memoryHistory, limit: historyLimit)
        append(MetricPoint(timestamp: timestamp, value: snapshot.bytesReceivedPerSecond), to: &networkReceiveHistory, limit: historyLimit)
        append(MetricPoint(timestamp: timestamp, value: snapshot.bytesSentPerSecond), to: &networkSendHistory, limit: historyLimit)
        append(
            MetricPoint(
                timestamp: timestamp,
                value: snapshot.bytesReceivedPerSecond + snapshot.bytesSentPerSecond
            ),
            to: &networkCombinedHistory,
            limit: historyLimit
        )
        append(
            MetricPoint(timestamp: timestamp, value: snapshot.diskBytesPerSecond),
            to: &diskHistory,
            limit: historyLimit
        )
    }

    private func append(_ point: MetricPoint, to history: inout [MetricPoint], limit: Int) {
        history.append(point)
        if history.count > limit {
            history.removeFirst(history.count - limit)
        }
    }

    private func heatScore(for process: ProcessSnapshot) -> Double {
        let memoryShare = performance.totalMemoryBytes > 0
            ? Double(process.memoryBytes) / Double(performance.totalMemoryBytes) * 100
            : 0
        return max(process.cpuPercent, memoryShare)
    }
}
