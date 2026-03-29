import AppKit
import Foundation

struct ProcessSnapshot: Identifiable, Hashable {
    let id: Int32
    let pid: Int32
    let name: String
    let bundleIdentifier: String?
    let path: String?
    let cpuPercent: Double
    let memoryBytes: UInt64
    let threadCount: Int
    let bytesReceivedPerSecond: Double
    let bytesSentPerSecond: Double
    let totalBytesReceived: UInt64
    let totalBytesSent: UInt64
    let isApp: Bool
    let icon: NSImage?

    var networkActivityPerSecond: Double {
        bytesReceivedPerSecond + bytesSentPerSecond
    }
}

struct PerformanceSnapshot {
    let cpuUsagePercent: Double
    let usedMemoryBytes: UInt64
    let totalMemoryBytes: UInt64
    let availableMemoryBytes: UInt64
    let wiredMemoryBytes: UInt64
    let compressedMemoryBytes: UInt64
    let swapUsedBytes: UInt64
    let swapTotalBytes: UInt64
    let bytesReceivedPerSecond: Double
    let bytesSentPerSecond: Double
    let totalBytesReceived: UInt64
    let totalBytesSent: UInt64
    let diskBytesPerSecond: Double
    let totalDiskBytesTransferred: UInt64
    let processCount: Int
    let threadCount: Int
    let logicalProcessorCount: Int
    let physicalProcessorCount: Int
    let uptime: TimeInterval
    let cpuName: String
    let cpuBaseFrequencyHz: UInt64?

    var memoryUsagePercent: Double {
        guard totalMemoryBytes > 0 else { return 0 }
        return (Double(usedMemoryBytes) / Double(totalMemoryBytes)) * 100
    }

    var swapUsagePercent: Double {
        guard swapTotalBytes > 0 else { return 0 }
        return (Double(swapUsedBytes) / Double(swapTotalBytes)) * 100
    }

    static let empty = PerformanceSnapshot(
        cpuUsagePercent: 0,
        usedMemoryBytes: 0,
        totalMemoryBytes: 0,
        availableMemoryBytes: 0,
        wiredMemoryBytes: 0,
        compressedMemoryBytes: 0,
        swapUsedBytes: 0,
        swapTotalBytes: 0,
        bytesReceivedPerSecond: 0,
        bytesSentPerSecond: 0,
        totalBytesReceived: 0,
        totalBytesSent: 0,
        diskBytesPerSecond: 0,
        totalDiskBytesTransferred: 0,
        processCount: 0,
        threadCount: 0,
        logicalProcessorCount: 0,
        physicalProcessorCount: 0,
        uptime: 0,
        cpuName: "Mac CPU",
        cpuBaseFrequencyHz: nil
    )
}

struct MetricPoint: Identifiable, Hashable {
    let timestamp: Date
    let value: Double

    var id: TimeInterval {
        timestamp.timeIntervalSinceReferenceDate
    }
}

enum TaskManagerSection: String, CaseIterable, Identifiable {
    case processes = "Processes"
    case performance = "Performance"

    var id: String { rawValue }
}

enum PerformanceMetricKind: String, CaseIterable, Identifiable {
    case cpu = "CPU"
    case memory = "Memory"
    case network = "Network"
    case disk = "Disk"

    var id: String { rawValue }
}
