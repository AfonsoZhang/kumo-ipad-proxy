import Foundation

public enum SubscriptionFormat: String, Sendable {
    case shareLinks
    case clashYAML
    case hostPortList
    case base64Encoded

    public var title: String {
        switch self {
        case .shareLinks: "分享链接"
        case .clashYAML: "Clash / Mihomo YAML"
        case .hostPortList: "IP:端口 列表"
        case .base64Encoded: "Base64 订阅"
        }
    }
}

public struct SubscriptionImport: Sendable {
    public var profiles: [ProxyProfile]
    public var issues: [String]
    public var format: SubscriptionFormat

    public init(profiles: [ProxyProfile], issues: [String], format: SubscriptionFormat) {
        self.profiles = profiles
        self.issues = issues
        self.format = format
    }
}

public enum SubscriptionParser {
    /// Accepts exported share links, base64 subscriptions, a Clash `proxies:` block,
    /// and plain `host:port[:user:pass]` lines (including Miya IP style hand-outs).
    public static func parse(_ input: String, sourceName: String = "") -> SubscriptionImport {
        let text = input
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            return SubscriptionImport(profiles: [], issues: ["内容为空"], format: .shareLinks)
        }
        if isClash(text) {
            var result = ClashSubscriptionParser.parse(text, sourceName: sourceName)
            if !sourceName.isEmpty {
                for index in result.profiles.indices { result.profiles[index].source = sourceName }
            }
            return result
        }
        if !text.contains("://") {
            if let decoded = ProxyLinkParser.decodeBase64(text),
               let decodedText = String(data: decoded, encoding: .utf8),
               decodedText.contains("://") || isClash(decodedText) {
                var result = parse(decodedText, sourceName: sourceName)
                result.format = .base64Encoded
                return result
            }
            let hostResult = parseHostPortLines(text, sourceName: sourceName)
            if !hostResult.profiles.isEmpty || hostResult.issues.count < 2 {
                return hostResult
            }
            return SubscriptionImport(
                profiles: [],
                issues: ["无法识别这些内容。请粘贴分享链接、Base64 订阅、Clash YAML 或 IP:端口[:账号:密码]。"],
                format: .hostPortList
            )
        }
        return parseMixedText(text, sourceName: sourceName)
    }

    private static func isClash(_ text: String) -> Bool {
        text.components(separatedBy: .newlines).contains {
            let trimmed = $0.trimmingCharacters(in: .whitespaces)
            return trimmed == "proxies:" || trimmed.hasPrefix("proxies: ")
        }
    }

    private static func parseHostPortLines(_ text: String, sourceName: String) -> SubscriptionImport {
        var profiles: [ProxyProfile] = []
        var issues: [String] = []
        for (lineNumber, line) in text.components(separatedBy: .newlines).enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
            if let profile = ProxyLinkParser.parseQuickHostLine(trimmed) {
                var value = profile
                value.source = sourceName
                profiles.append(value)
            } else {
                issues.append("第 \(lineNumber + 1) 行无法识别")
            }
        }
        return SubscriptionImport(
            profiles: dedupe(profiles),
            issues: issues,
            format: profiles.isEmpty ? .shareLinks : .hostPortList
        )
    }

    private static func parseMixedText(_ text: String, sourceName: String) -> SubscriptionImport {
        var profiles: [ProxyProfile] = []
        var issues: [String] = []
        var hadLink = false
        for (lineNumber, line) in text.components(separatedBy: .newlines).enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
            if trimmed.contains("://") {
                hadLink = true
                let chunks = splitLinkLine(trimmed)
                for chunk in chunks {
                    do {
                        var profile = try ProxyLinkParser.parse(chunk)
                        profile.source = sourceName
                        profiles.append(profile)
                    } catch {
                        issues.append("第 \(lineNumber + 1) 行：\(error.localizedDescription)")
                    }
                }
            } else if let quick = ProxyLinkParser.parseQuickHostLine(trimmed) {
                var profile = quick
                profile.source = sourceName
                profiles.append(profile)
            } else {
                issues.append("第 \(lineNumber + 1) 行无法识别")
            }
        }
        return SubscriptionImport(
            profiles: dedupe(profiles),
            issues: issues,
            format: hadLink ? .shareLinks : .hostPortList
        )
    }

    private static let schemeRegex: NSRegularExpression = {
        // swiftlint:disable:next force_try
        try! NSRegularExpression(
            pattern: "(?i)(?<![a-z0-9])(?:vless|vmess|trojan|ss|hysteria2|hy2|socks5h?|socks|https?)://"
        )
    }()

    /// Several exported links are often pasted on one line separated by spaces.
    private static func splitLinkLine(_ line: String) -> [String] {
        let ns = line as NSString
        let matches = schemeRegex.matches(in: line, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return [line] }
        var links: [String] = []
        for (index, match) in matches.enumerated() {
            let start = match.range.location
            let end = index + 1 < matches.count ? matches[index + 1].range.location : ns.length
            let chunk = ns.substring(with: NSRange(location: start, length: end - start))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !chunk.isEmpty { links.append(chunk) }
        }
        return links
    }

    private static func dedupe(_ profiles: [ProxyProfile]) -> [ProxyProfile] {
        var seen = Set<String>()
        return profiles.filter { seen.insert($0.dedupeKey).inserted }
    }
}
