import Foundation

public enum KumoFormat {
    public static func bytes(_ value: Int64) -> String {
        let absolute = Double(max(0, value))
        let units = ["B", "KB", "MB", "GB", "TB"]
        var number = absolute
        var index = 0
        while number >= 1024, index < units.count - 1 {
            number /= 1024
            index += 1
        }
        if index == 0 {
            return "\(Int(number)) \(units[index])"
        }
        if number >= 100 {
            return String(format: "%.0f %@", number, units[index])
        }
        if number >= 10 {
            return String(format: "%.1f %@", number, units[index])
        }
        return String(format: "%.2f %@", number, units[index])
    }

    public static func rate(_ value: Double) -> String {
        "\(bytes(Int64(max(0, value))))/s"
    }

    public static func duration(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval))
        let days = total / 86_400
        let hours = (total % 86_400) / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if days > 0 {
            return String(format: "%d天 %02d:%02d:%02d", days, hours, minutes, seconds)
        }
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }

    public static func clock(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }

    public static func millisecondLatency(_ milliseconds: Int?) -> String {
        guard let milliseconds else { return "-- ms" }
        return "\(milliseconds) ms"
    }
}

extension Array where Element == String {
    /// Domain suffix lists accept lines, commas and full-width commas. Scheme and wildcard prefixes are removed.
    public func normalizedDomainList() -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for raw in self {
            let parts = raw
                .replacingOccurrences(of: "，", with: ",")
                .replacingOccurrences(of: "。", with: ".")
                .components(separatedBy: CharacterSet(charactersIn: ",;\n\t "))
            for part in parts {
                var value = part.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                value = value.replacingOccurrences(of: "*.", with: "")
                value = value.replacingOccurrences(of: "domain:", with: "")
                value = value.trimmingCharacters(in: CharacterSet(charactersIn: ". "))
                if value.hasPrefix("https://") || value.hasPrefix("http://") { continue }
                guard !value.isEmpty, value.contains(".") || value == "cn" else { continue }
                if value.contains("/") || value.contains(":") || value.contains("@") { continue }
                if seen.insert(value).inserted {
                    result.append(value)
                }
            }
        }
        return result
    }
}
