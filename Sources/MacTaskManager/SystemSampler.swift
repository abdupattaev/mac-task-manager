import AppKit
import Darwin
import Foundation

struct SampleResult {
    let processes: [ProcessSnapshot]
    let performance: PerformanceSnapshot
}

enum SamplerError: Error {
    case cpuCountersUnavailable
    case memoryStatsUnavailable
}

actor SystemSampler {
    private var previousCPUTimeByPID: [Int32: UInt64] = [:]
    private var previousProcessNetworkBytesByPID: [Int32: (received: UInt64, sent: UInt64)] = [:]
    private var previousHostCPUTicks: host_cpu_load_info_data_t?
    private var previousSystemNetworkTotals: (received: UInt64, sent: UInt64)?
    private var previousDiskMegabytesTransferred: Double?
    private var previousSampleDate: Date?
    private var visualCacheByPID: [Int32: CachedVisualInfo] = [:]
    private var hardwareSummary: HardwareSummary?

    func sample(interval: TimeInterval) async throws -> SampleResult {
        let sampleDate = Date()
        let elapsed = max(previousSampleDate.map { sampleDate.timeIntervalSince($0) } ?? interval, 0.5)
        let networkByPID = fetchNetworkBytesByPID()
        let processes = try fetchProcesses(elapsed: elapsed, networkByPID: networkByPID)
        let performance = try fetchPerformance(elapsed: elapsed, processes: processes)

        previousSampleDate = sampleDate
        return SampleResult(processes: processes, performance: performance)
    }

    private func fetchProcesses(
        elapsed: TimeInterval,
        networkByPID: [Int32: (received: UInt64, sent: UInt64)]
    ) throws -> [ProcessSnapshot] {
        let pids = try listProcessIDs()
        var snapshots: [ProcessSnapshot] = []
        var nextCPUTimeByPID: [Int32: UInt64] = [:]
        var activePIDs = Set<Int32>()

        for pid in pids where pid > 0 {
            guard let info = readProcessInfo(for: pid) else { continue }
            activePIDs.insert(pid)

            let currentCPUTime = info.userTime + info.systemTime
            nextCPUTimeByPID[pid] = currentCPUTime

            let previousCPUTime = previousCPUTimeByPID[pid] ?? currentCPUTime
            let cpuDelta = currentCPUTime >= previousCPUTime ? currentCPUTime - previousCPUTime : 0
            let cpuPercent = (Double(cpuDelta) / (elapsed * 1_000_000_000)) * 100

            let currentNetwork = networkByPID[pid] ?? (0, 0)
            let previousNetwork = previousProcessNetworkBytesByPID[pid] ?? currentNetwork
            let bytesReceivedPerSecond = Double(currentNetwork.received &- previousNetwork.received) / elapsed
            let bytesSentPerSecond = Double(currentNetwork.sent &- previousNetwork.sent) / elapsed

            snapshots.append(ProcessSnapshot(
                id: pid,
                pid: pid,
                name: info.name,
                bundleIdentifier: info.bundleIdentifier,
                path: info.path,
                cpuPercent: max(cpuPercent, 0),
                memoryBytes: info.memoryBytes,
                threadCount: info.threadCount,
                bytesReceivedPerSecond: max(bytesReceivedPerSecond, 0),
                bytesSentPerSecond: max(bytesSentPerSecond, 0),
                totalBytesReceived: currentNetwork.received,
                totalBytesSent: currentNetwork.sent,
                isApp: info.isApp,
                icon: info.icon
            ))
        }

        previousCPUTimeByPID = nextCPUTimeByPID
        previousProcessNetworkBytesByPID = networkByPID
        visualCacheByPID = visualCacheByPID.filter { activePIDs.contains($0.key) }
        return snapshots
    }

    private func fetchPerformance(elapsed: TimeInterval, processes: [ProcessSnapshot]) throws -> PerformanceSnapshot {
        let cpuUsagePercent = try fetchSystemCPUUsage()
        let memory = try fetchMemoryUsage()
        let currentNetworkTotals = fetchSystemNetworkTotals()
        let previousTotals = previousSystemNetworkTotals ?? currentNetworkTotals
        previousSystemNetworkTotals = currentNetworkTotals
        let diskSnapshot = fetchDiskSnapshot(elapsed: elapsed)
        let hardware = hardwareSummary ?? loadHardwareSummary()
        hardwareSummary = hardware

        return PerformanceSnapshot(
            cpuUsagePercent: cpuUsagePercent,
            usedMemoryBytes: memory.used,
            totalMemoryBytes: memory.total,
            availableMemoryBytes: memory.available,
            wiredMemoryBytes: memory.wired,
            compressedMemoryBytes: memory.compressed,
            swapUsedBytes: memory.swapUsed,
            swapTotalBytes: memory.swapTotal,
            bytesReceivedPerSecond: Double(currentNetworkTotals.received &- previousTotals.received) / elapsed,
            bytesSentPerSecond: Double(currentNetworkTotals.sent &- previousTotals.sent) / elapsed,
            totalBytesReceived: currentNetworkTotals.received,
            totalBytesSent: currentNetworkTotals.sent,
            diskBytesPerSecond: diskSnapshot.bytesPerSecond,
            totalDiskBytesTransferred: diskSnapshot.totalBytesTransferred,
            processCount: processes.count,
            threadCount: processes.reduce(0) { $0 + $1.threadCount },
            logicalProcessorCount: hardware.logicalProcessorCount,
            physicalProcessorCount: hardware.physicalProcessorCount,
            uptime: ProcessInfo.processInfo.systemUptime,
            cpuName: hardware.cpuName,
            cpuBaseFrequencyHz: hardware.cpuBaseFrequencyHz
        )
    }

    private func listProcessIDs() throws -> [Int32] {
        let count = proc_listallpids(nil, 0)
        let buffer = UnsafeMutablePointer<pid_t>.allocate(capacity: Int(count))
        defer { buffer.deallocate() }

        let copiedCount = Int(proc_listallpids(buffer, Int32(count * Int32(MemoryLayout<pid_t>.stride))))
        return Array(UnsafeBufferPointer(start: buffer, count: copiedCount))
    }

    private func readProcessInfo(for pid: Int32) -> ProcessInfoRecord? {
        var taskInfo = proc_taskinfo()
        let taskInfoSize = MemoryLayout<proc_taskinfo>.stride
        let taskInfoResult = withUnsafeMutablePointer(to: &taskInfo) { pointer in
            proc_pidinfo(pid, PROC_PIDTASKINFO, 0, pointer, Int32(taskInfoSize))
        }
        guard taskInfoResult == taskInfoSize else { return nil }

        let visuals = cachedVisualInfo(for: pid)
        return ProcessInfoRecord(
            name: visuals.name,
            path: visuals.path,
            bundleIdentifier: visuals.bundleIdentifier,
            userTime: taskInfo.pti_total_user,
            systemTime: taskInfo.pti_total_system,
            memoryBytes: taskInfo.pti_resident_size,
            threadCount: Int(taskInfo.pti_threadnum),
            isApp: visuals.isApp,
            icon: visuals.icon
        )
    }

    private func cachedVisualInfo(for pid: Int32) -> CachedVisualInfo {
        if let cached = visualCacheByPID[pid] {
            return cached
        }

        var nameBuffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        let nameLength = proc_name(pid, &nameBuffer, UInt32(nameBuffer.count))
        let fallbackName = nameLength > 0
            ? String(decoding: nameBuffer.prefix { $0 != 0 }.map(UInt8.init), as: UTF8.self)
            : "PID \(pid)"

        var pathBuffer = [CChar](repeating: 0, count: Int(MAXPATHLEN * 4))
        let pathLength = proc_pidpath(pid, &pathBuffer, UInt32(pathBuffer.count))
        let path = pathLength > 0
            ? String(decoding: pathBuffer.prefix { $0 != 0 }.map(UInt8.init), as: UTF8.self)
            : nil

        let runningApp = NSRunningApplication(processIdentifier: pid)
        let cached = CachedVisualInfo(
            name: runningApp?.localizedName ?? fallbackName,
            bundleIdentifier: runningApp?.bundleIdentifier,
            path: path,
            isApp: runningApp != nil,
            icon: runningApp?.icon
        )

        visualCacheByPID[pid] = cached
        return cached
    }

    private func fetchNetworkBytesByPID() -> [Int32: (received: UInt64, sent: UInt64)] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/nettop")
        process.arguments = ["-P", "-L", "1", "-x", "-n", "-J", "bytes_in,bytes_out"]

        let outputPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
            let data = outputPipe.fileHandleForReading.readDataToEndOfFile()
            return parseNettopCSV(data)
        } catch {
            return [:]
        }
    }

    private func parseNettopCSV(_ data: Data) -> [Int32: (received: UInt64, sent: UInt64)] {
        guard let raw = String(data: data, encoding: .utf8) else { return [:] }

        var values: [Int32: (received: UInt64, sent: UInt64)] = [:]
        for line in raw.split(whereSeparator: \.isNewline) {
            let columns = line.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
            guard columns.count >= 3 else { continue }
            let identifier = columns[0]
            guard identifier.isEmpty == false else { continue }
            guard let pidSeparator = identifier.lastIndex(of: "."),
                  let pid = Int32(identifier[identifier.index(after: pidSeparator)...]) else {
                continue
            }

            values[pid] = (UInt64(columns[1]) ?? 0, UInt64(columns[2]) ?? 0)
        }
        return values
    }

    private func fetchSystemCPUUsage() throws -> Double {
        var cpuInfo = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &cpuInfo) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }

        guard result == KERN_SUCCESS else { throw SamplerError.cpuCountersUnavailable }

        defer { previousHostCPUTicks = cpuInfo }

        guard let previousHostCPUTicks else { return 0 }
        let userDelta = Double(cpuInfo.cpu_ticks.0 - previousHostCPUTicks.cpu_ticks.0)
        let systemDelta = Double(cpuInfo.cpu_ticks.1 - previousHostCPUTicks.cpu_ticks.1)
        let idleDelta = Double(cpuInfo.cpu_ticks.2 - previousHostCPUTicks.cpu_ticks.2)
        let niceDelta = Double(cpuInfo.cpu_ticks.3 - previousHostCPUTicks.cpu_ticks.3)
        let total = userDelta + systemDelta + idleDelta + niceDelta

        guard total > 0 else { return 0 }
        return ((userDelta + systemDelta + niceDelta) / total) * 100
    }

    private func fetchMemoryUsage() throws -> MemoryUsage {
        let totalMemory = ProcessInfo.processInfo.physicalMemory

        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }

        guard result == KERN_SUCCESS else { throw SamplerError.memoryStatsUnavailable }

        var pageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &pageSize)
        let pageSize64 = UInt64(pageSize)
        let free = UInt64(stats.free_count) * pageSize64
        let inactive = UInt64(stats.inactive_count) * pageSize64
        let wired = UInt64(stats.wire_count) * pageSize64
        let compressed = UInt64(stats.compressor_page_count) * pageSize64
        let available = free + inactive
        let used = totalMemory > available ? totalMemory - available : 0
        let swap = fetchSwapUsage()

        return MemoryUsage(
            used: used,
            total: totalMemory,
            available: available,
            wired: wired,
            compressed: compressed,
            swapUsed: swap.used,
            swapTotal: swap.total
        )
    }

    private func fetchSystemNetworkTotals() -> (received: UInt64, sent: UInt64) {
        var pointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&pointer) == 0, let first = pointer else { return (0, 0) }
        defer { freeifaddrs(pointer) }

        var bytesReceived: UInt64 = 0
        var bytesSent: UInt64 = 0
        var cursor: UnsafeMutablePointer<ifaddrs>? = first

        while let current = cursor {
            defer { cursor = current.pointee.ifa_next }

            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0
            guard isUp, isLoopback == false else { continue }
            guard current.pointee.ifa_addr?.pointee.sa_family == UInt8(AF_LINK) else { continue }
            guard let opaqueData = current.pointee.ifa_data else { continue }
            let data = opaqueData.assumingMemoryBound(to: if_data.self)

            bytesSent += UInt64(data.pointee.ifi_obytes)
            bytesReceived += UInt64(data.pointee.ifi_ibytes)
        }

        return (bytesReceived, bytesSent)
    }

    private func fetchDiskSnapshot(elapsed: TimeInterval) -> DiskSnapshot {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/iostat")
        process.arguments = ["-Id", "-c", "1"]

        let outputPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
            let data = outputPipe.fileHandleForReading.readDataToEndOfFile()
            let totalMegabytes = parseDiskMegabytes(from: data)
            let previous = previousDiskMegabytesTransferred ?? totalMegabytes
            previousDiskMegabytesTransferred = totalMegabytes
            let deltaMegabytes = max(totalMegabytes - previous, 0)
            return DiskSnapshot(
                bytesPerSecond: (deltaMegabytes * 1_048_576) / elapsed,
                totalBytesTransferred: UInt64(totalMegabytes * 1_048_576)
            )
        } catch {
            return DiskSnapshot(bytesPerSecond: 0, totalBytesTransferred: 0)
        }
    }

    private func parseDiskMegabytes(from data: Data) -> Double {
        guard let raw = String(data: data, encoding: .utf8) else { return 0 }
        let lines = raw
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.isEmpty == false }
        guard let valuesLine = lines.last else { return 0 }

        let tokens = valuesLine.split(whereSeparator: \.isWhitespace).map(String.init)
        guard tokens.count >= 3 else { return 0 }

        var totalMegabytes: Double = 0
        var index = 2
        while index < tokens.count {
            totalMegabytes += Double(tokens[index]) ?? 0
            index += 3
        }
        return totalMegabytes
    }

    private func fetchSwapUsage() -> SwapUsage {
        var usage = xsw_usage()
        var size = MemoryLayout<xsw_usage>.size
        guard sysctlbyname("vm.swapusage", &usage, &size, nil, 0) == 0 else {
            return SwapUsage(used: 0, total: 0)
        }
        return SwapUsage(used: usage.xsu_used, total: usage.xsu_total)
    }

    private func loadHardwareSummary() -> HardwareSummary {
        let cpuName = sysctlString("machdep.cpu.brand_string")
            ?? sysctlString("hw.model")
            ?? "Mac CPU"
        let logicalCount = Int(sysctlUInt64("hw.logicalcpu") ?? UInt64(ProcessInfo.processInfo.processorCount))
        let physicalCount = Int(sysctlUInt64("hw.physicalcpu") ?? UInt64(ProcessInfo.processInfo.activeProcessorCount))

        return HardwareSummary(
            cpuName: cpuName,
            logicalProcessorCount: logicalCount,
            physicalProcessorCount: physicalCount,
            cpuBaseFrequencyHz: sysctlUInt64("hw.cpufrequency")
        )
    }

    private func sysctlString(_ name: String) -> String? {
        var size: size_t = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 1 else { return nil }

        var buffer = [CChar](repeating: 0, count: Int(size))
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
        return String(decoding: buffer.prefix { $0 != 0 }.map(UInt8.init), as: UTF8.self)
    }

    private func sysctlUInt64(_ name: String) -> UInt64? {
        var value64: UInt64 = 0
        var size = MemoryLayout<UInt64>.size
        if sysctlbyname(name, &value64, &size, nil, 0) == 0 {
            return value64
        }

        var value32: UInt32 = 0
        size = MemoryLayout<UInt32>.size
        guard sysctlbyname(name, &value32, &size, nil, 0) == 0 else { return nil }
        return UInt64(value32)
    }
}

private struct ProcessInfoRecord {
    let name: String
    let path: String?
    let bundleIdentifier: String?
    let userTime: UInt64
    let systemTime: UInt64
    let memoryBytes: UInt64
    let threadCount: Int
    let isApp: Bool
    let icon: NSImage?
}

private struct CachedVisualInfo {
    let name: String
    let bundleIdentifier: String?
    let path: String?
    let isApp: Bool
    let icon: NSImage?
}

private struct MemoryUsage {
    let used: UInt64
    let total: UInt64
    let available: UInt64
    let wired: UInt64
    let compressed: UInt64
    let swapUsed: UInt64
    let swapTotal: UInt64
}

private struct HardwareSummary {
    let cpuName: String
    let logicalProcessorCount: Int
    let physicalProcessorCount: Int
    let cpuBaseFrequencyHz: UInt64?
}

private struct DiskSnapshot {
    let bytesPerSecond: Double
    let totalBytesTransferred: UInt64
}

private struct SwapUsage {
    let used: UInt64
    let total: UInt64
}
