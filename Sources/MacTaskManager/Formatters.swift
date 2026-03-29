import Foundation

enum TaskFormatter {
    static func cpu(_ value: Double) -> String {
        String(format: "%.1f%%", value)
    }

    static func percent(_ value: Double) -> String {
        String(format: "%.0f%%", value)
    }

    static func bytes(_ value: UInt64) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(value), countStyle: .memory)
    }

    static func rate(_ value: Double) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(value), countStyle: .binary) + "/s"
    }

    static func megabytesPerSecond(_ value: Double) -> String {
        String(format: "%.1f MB/s", value / 1_048_576)
    }

    static func gigabytes(_ bytes: UInt64) -> String {
        String(format: "%.1f GB", Double(bytes) / 1_073_741_824)
    }

    static func hertz(_ value: UInt64?) -> String {
        guard let value, value > 0 else { return "System managed" }
        let gigahertz = Double(value) / 1_000_000_000
        return String(format: "%.2f GHz", gigahertz)
    }

    static func uptime(_ value: TimeInterval) -> String {
        let totalSeconds = Int(value)
        let days = totalSeconds / 86_400
        let hours = (totalSeconds % 86_400) / 3_600
        let minutes = (totalSeconds % 3_600) / 60
        let seconds = totalSeconds % 60

        if days > 0 {
            return String(format: "%dd %02d:%02d:%02d", days, hours, minutes, seconds)
        }

        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }
}
