import Foundation

/// A deliberately small YAML reader for the `proxies:` block used by Clash / Mihomo subscriptions.
/// It understands block maps, nested maps, flow maps and enough scalar syntax for proxy definitions.
/// It is not a general YAML implementation.
enum ClashSubscriptionParser {
    static func parse(_ text: String, sourceName: String) -> SubscriptionImport {
        let lines = text.components(separatedBy: .newlines)
        guard let headerIndex = lines.firstIndex(where: {
            let trimmed = $0.trimmingCharacters(in: .whitespaces)
            return trimmed == "proxies:" || trimmed.hasPrefix("proxies: ")
        }) else {
            return SubscriptionImport(profiles: [], issues: ["没有找到 proxies: 区块"], format: .clashYAML)
        }
        let headerIndent = indent(of: lines[headerIndex])
        var block: [String] = []
        var index = headerIndex + 1
        while index < lines.count {
            let line = lines[index]
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if !trimmed.isEmpty && !trimmed.hasPrefix("#") && indent(of: line) <= headerIndent {
                break
            }
            block.append(line)
            index += 1
        }

        var items: [[String: Any]] = []
        var cursor = 0
        var issues: [String] = []
        while cursor < block.count {
            let rawLine = block[cursor]
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") {
                cursor += 1
                continue
            }
            let lineIndent = indent(of: rawLine)
            guard trimmed.hasPrefix("-") else {
                cursor += 1
                continue
            }
            let content = trimmed.dropFirst().trimmingCharacters(in: .whitespaces)
            var mapLines: [(Int, String)] = []
            if !content.isEmpty {
                mapLines.append((lineIndent + 2, content))
            }
            cursor += 1
            while cursor < block.count {
                let next = block[cursor]
                let nextTrimmed = next.trimmingCharacters(in: .whitespaces)
                if nextTrimmed.isEmpty || nextTrimmed.hasPrefix("#") {
                    cursor += 1
                    continue
                }
                if indent(of: next) <= lineIndent {
                    break
                }
                mapLines.append((indent(of: next), nextTrimmed))
                cursor += 1
            }
            if mapLines.count == 1, mapLines[0].1.hasPrefix("{"), mapLines[0].1.hasSuffix("}") {
                items.append(parseFlowMapping(mapLines[0].1))
            } else if let map = parseMapping(mapLines) {
                items.append(map)
            }
        }

        var profiles: [ProxyProfile] = []
        for (itemIndex, item) in items.enumerated() {
            let name = value(item, "name")
            do {
                if let profile = try convert(item, sourceName: sourceName) {
                    profiles.append(profile)
                } else {
                    let label = name.isEmpty ? "第 \(itemIndex + 1) 项" : "「\(name)」"
                    issues.append("\(label) 的协议类型暂不支持")
                }
            } catch {
                let label = name.isEmpty ? "第 \(itemIndex + 1) 项" : "「\(name)」"
                issues.append("\(label)：\(error.localizedDescription)")
            }
        }

        var seen = Set<String>()
        let unique = profiles.filter { seen.insert($0.dedupeKey).inserted }
        if unique.isEmpty && issues.isEmpty {
            issues.append("proxies 区块中没有可读取的节点")
        }
        return SubscriptionImport(profiles: unique, issues: issues, format: .clashYAML)
    }

    // MARK: - Proxy object conversion

    private static func convert(_ map: [String: Any], sourceName: String) throws -> ProxyProfile? {
        guard let rawType = value(map, "type").nonEmptyLowercased else {
            throw SimpleYAMLError("缺少 type")
        }
        let proto: ProxyProtocol
        switch rawType {
        case "ss", "shadowsocks": proto = .shadowsocks
        case "socks", "socks5", "socks5h": proto = .socks5
        case "http", "https": proto = .http
        case "vmess": proto = .vmess
        case "vless": proto = .vless
        case "trojan": proto = .trojan
        case "hysteria2", "hy2": proto = .hysteria2
        default: return nil
        }

        let server = value(map, "server")
        guard !server.isEmpty else { throw SimpleYAMLError("缺少 server") }
        guard let port = Int(value(map, "port")), (1...65535).contains(port) else {
            throw SimpleYAMLError("缺少有效 port")
        }
        let name = value(map, "name")
        let isTLS = boolValue(map, "tls")
        let skipVerify = boolValue(map, "skip-cert-verify")
        let sni = firstNonEmpty(value(map, "sni"), value(map, "servername"), server)
        let fingerprint = firstNonEmpty(value(map, "client-fingerprint"), value(map, "fingerprint"))
        let network = firstNonEmpty(value(map, "network"), "tcp").lowercased()
        let reality = mapValue(map, "reality-opts")
        let realityEnabled = reality != nil
        let transport = try clashTransport(network, map: map)

        var profile = ProxyProfile(
            name: name.isEmpty ? "\(proto.title) · \(server):\(port)" : name,
            proto: proto,
            host: server,
            port: port,
            username: value(map, "username"),
            password: value(map, "password"),
            uuid: value(map, "uuid"),
            alterID: Int(firstNonEmpty(value(map, "alterId"), value(map, "alter-id"))) ?? 0,
            flow: value(map, "flow"),
            cipher: value(map, "cipher"),
            transport: transport.kind,
            path: transport.path,
            hostHeader: transport.hostHeader,
            serviceName: transport.serviceName,
            tls: proto == .trojan || proto == .hysteria2 || isTLS || realityEnabled,
            sni: sni,
            allowInsecure: skipVerify,
            fingerprint: fingerprint.isEmpty ? (network == "tcp" ? "" : (isTLS || realityEnabled ? "chrome" : "")) : fingerprint,
            reality: realityEnabled && proto == .vless,
            realityPublicKey: reality.flatMap { value($0, "public-key").nonEmpty ?? value($0, "publickey").nonEmpty } ?? "",
            realityShortID: reality.flatMap { value($0, "short-id").nonEmpty ?? value($0, "shortid").nonEmpty } ?? "",
            obfs: firstNonEmpty(value(map, "obfs"), value(map, "obfs-type")),
            obfsPassword: firstNonEmpty(value(map, "obfs-password"), value(map, "obfs_password")),
            source: sourceName
        )
        if proto == .hysteria2 {
            let auth = firstNonEmpty(value(map, "auth"), value(map, "auth-str"))
            if !auth.isEmpty && profile.password.isEmpty { profile.password = auth }
        }
        if proto == .http {
            profile.tls = isTLS || rawType == "https"
            profile.fingerprint = ""
        }
        if proto == .shadowsocks {
            let plugin = value(map, "plugin").lowercased()
            if !plugin.isEmpty && plugin != "none" {
                throw SimpleYAMLError("暂不支持带插件的 Shadowsocks")
            }
            if profile.cipher.isEmpty { throw SimpleYAMLError("缺少 cipher") }
        }
        if proto == .vmess && profile.cipher.isEmpty { profile.cipher = "auto" }
        if proto == .vless && profile.cipher.isEmpty { profile.cipher = "auto" }
        if realityEnabled && proto == .vless {
            profile.tls = true
            if profile.fingerprint.isEmpty { profile.fingerprint = "chrome" }
        }
        profile.normalize()
        if let error = profile.validationError {
            throw SimpleYAMLError(error)
        }
        return profile
    }

    private static func clashTransport(_ network: String, map: [String: Any]) throws -> TransportResult {
        switch network {
        case "", "tcp", "raw":
            return TransportResult(kind: .tcp)
        case "ws", "websocket":
            let ws = mapValue(map, "ws-opts")
            let legacyHeaders = mapValue(map, "ws-headers")
            let headers = ws.flatMap { mapValue($0, "headers") } ?? legacyHeaders
            let path = firstNonEmpty(ws.flatMap { value($0, "path") } ?? "", value(map, "ws-path"))
            let host = firstNonEmpty(headerValue(headers, "Host"), value(map, "ws-host"))
            return TransportResult(kind: .ws, path: path.isEmpty ? "/" : path, hostHeader: host)
        case "grpc", "gun":
            let grpc = mapValue(map, "grpc-opts")
            let service = firstNonEmpty(grpc.flatMap { value($0, "grpc-service-name") } ?? "", value(map, "grpc-service-name"))
            return TransportResult(kind: .grpc, path: service, hostHeader: "", serviceName: service)
        case "http", "h2":
            let h2 = mapValue(map, "h2-opts") ?? mapValue(map, "http-opts")
            let header = mapValue(map, "http-opts").flatMap { mapValue($0, "headers") }
            let host = firstNonEmpty(firstListValue(h2.flatMap { mapValue($0, "host") }), headerValue(header, "Host"))
            let path = firstNonEmpty(firstListValue(h2.flatMap { mapValue($0, "path") }), firstNonEmpty(value(h2 ?? [:], "path")))
            return TransportResult(kind: .http, path: path, hostHeader: host)
        default:
            throw SimpleYAMLError("暂不支持 \(network) 传输")
        }
    }

    private struct TransportResult {
        var kind: TransportKind
        var path: String = ""
        var hostHeader: String = ""
        var serviceName: String = ""
    }

    // MARK: - Mini YAML map parser

    /// Input lines are trimmed and carry their indentation. Returned maps may nest dictionaries or string arrays.
    private static func parseMapping(_ lines: [(Int, String)]) -> [String: Any]? {
        guard let baseIndent = lines.first?.0 else { return nil }
        var result: [String: Any] = [:]
        var index = 0
        while index < lines.count {
            let (lineIndent, text) = lines[index]
            if lineIndent < baseIndent { break }
            if lineIndent > baseIndent {
                index += 1
                continue
            }
            guard let (key, rawValue) = splitKeyValue(text) else {
                index += 1
                continue
            }
            let cleanKey = unquote(key)
            let valueText = rawValue.trimmingCharacters(in: .whitespaces)
            if valueText.isEmpty {
                var next = index + 1
                while next < lines.count, lines[next].1.isEmpty { next += 1 }
                if next < lines.count, lines[next].0 > baseIndent {
                    let childIndent = lines[next].0
                    var child: [(Int, String)] = []
                    var cursor = next
                    while cursor < lines.count, lines[cursor].0 >= childIndent {
                        child.append(lines[cursor])
                        cursor += 1
                    }
                    if lines[next].1.hasPrefix("-") {
                        result[cleanKey] = parseSequence(child)
                    } else if let nested = parseMapping(child) {
                        result[cleanKey] = nested
                    }
                    index = cursor
                    continue
                } else {
                    result[cleanKey] = ""
                    index += 1
                    continue
                }
            }
            if valueText.hasPrefix("{"), valueText.hasSuffix("}") {
                result[cleanKey] = parseFlowMapping(valueText)
            } else if valueText.hasPrefix("["), valueText.hasSuffix("]") {
                result[cleanKey] = parseFlowArray(valueText)
            } else {
                result[cleanKey] = unquote(valueText)
            }
            index += 1
        }
        return result.isEmpty ? nil : result
    }

    private static func parseSequence(_ lines: [(Int, String)]) -> [String] {
        var values: [String] = []
        for (_, text) in lines where text.hasPrefix("-") {
            let value = text.dropFirst().trimmingCharacters(in: .whitespaces)
            if !value.isEmpty, !value.contains(": ") {
                values.append(unquote(value))
            }
        }
        return values
    }

    private static func parseFlowMapping(_ source: String) -> [String: Any] {
        var result: [String: Any] = [:]
        let body = source.trimmingCharacters(in: CharacterSet(charactersIn: "{} "))
        for part in splitFlow(body, separator: ",") {
            guard let (key, value) = splitKeyValue(part) else { continue }
            let trimmedValue = value.trimmingCharacters(in: .whitespaces)
            if trimmedValue.hasPrefix("["), trimmedValue.hasSuffix("]") {
                result[unquote(key)] = parseFlowArray(trimmedValue)
            } else {
                result[unquote(key)] = unquote(trimmedValue)
            }
        }
        return result
    }

    private static func parseFlowArray(_ source: String) -> [String] {
        let body = source.trimmingCharacters(in: CharacterSet(charactersIn: "[] "))
        guard !body.isEmpty else { return [] }
        return splitFlow(body, separator: ",").map { unquote($0.trimmingCharacters(in: .whitespaces)) }
    }

    private static func splitFlow(_ source: String, separator: Character) -> [String] {
        var parts: [String] = []
        var current = ""
        var depth = 0
        var quote: Character?
        for character in source {
            if let activeQuote = quote {
                current.append(character)
                if character == activeQuote { quote = nil }
                continue
            }
            if character == "\"" || character == "'" {
                quote = character
                current.append(character)
            } else if character == "{" || character == "[" {
                depth += 1
                current.append(character)
            } else if character == "}" || character == "]" {
                depth -= 1
                current.append(character)
            } else if character == separator && depth == 0 {
                parts.append(current)
                current = ""
            } else {
                current.append(character)
            }
        }
        if !current.isEmpty { parts.append(current) }
        return parts
    }

    private static func splitKeyValue(_ text: String) -> (String, String)? {
        var quote: Character?
        var depth = 0
        let characters = Array(text)
        for index in characters.indices {
            let character = characters[index]
            if let activeQuote = quote {
                if character == activeQuote { quote = nil }
                continue
            }
            if character == "\"" || character == "'" {
                quote = character
            } else if character == "{" || character == "[" {
                depth += 1
            } else if character == "}" || character == "]" {
                depth -= 1
            } else if character == ":", depth == 0 {
                let next = index + 1
                if next == characters.count || characters[next].isWhitespace {
                    let key = String(characters[..<index]).trimmingCharacters(in: .whitespaces)
                    let value = String(characters[(index + 1)...]).trimmingCharacters(in: .whitespaces)
                    return (key, value)
                }
            }
        }
        return nil
    }

    private static func unquote(_ raw: String) -> String {
        var value = raw.trimmingCharacters(in: .whitespaces)
        if value.count >= 2, value.first == "\"", value.last == "\"" {
            value.removeFirst()
            value.removeLast()
            value = value
                .replacingOccurrences(of: "\\\"", with: "\"")
                .replacingOccurrences(of: "\\n", with: "\n")
                .replacingOccurrences(of: "\\\\", with: "\\")
            return value
        }
        if value.count >= 2, value.first == "'", value.last == "'" {
            value.removeFirst()
            value.removeLast()
            value = value.replacingOccurrences(of: "''", with: "'")
            return value
        }
        return value
    }

    // MARK: - Value lookup helpers

    private static func indent(of line: String) -> Int {
        line.prefix(while: { $0 == " " || $0 == "\t" }).reduce(0) { $0 + ($1 == "\t" ? 2 : 1) }
    }

    private static func value(_ map: [String: Any], _ key: String) -> String {
        guard let found = map.first(where: { $0.key.lowercased() == key.lowercased() })?.value else { return "" }
        if let string = found as? String { return string }
        if let number = found as? NSNumber { return number.stringValue }
        return ""
    }

    private static func mapValue(_ map: [String: Any], _ key: String) -> [String: Any]? {
        map.first(where: { $0.key.lowercased() == key.lowercased() })?.value as? [String: Any]
    }

    private static func boolValue(_ map: [String: Any], _ key: String) -> Bool {
        let raw = value(map, key).lowercased()
        return raw == "true" || raw == "yes" || raw == "1" || raw == "on"
    }

    private static func headerValue(_ map: [String: Any]?, _ key: String) -> String {
        guard let map else { return "" }
        return value(map, key)
    }

    private static func firstListValue(_ value: Any?) -> String {
        if let string = value as? String {
            if let first = string.split(separator: ",").first {
                return String(first).trimmingCharacters(in: .whitespaces)
            }
            return string
        }
        if let list = value as? [String] {
            return list.first ?? ""
        }
        return ""
    }

    private static func firstNonEmpty(_ values: String?...) -> String {
        for value in values {
            if let value, !value.trimmingCharacters(in: .whitespaces).isEmpty {
                return value.trimmingCharacters(in: .whitespaces)
            }
        }
        return ""
    }

    private struct SimpleYAMLError: LocalizedError {
        let message: String
        init(_ message: String) { self.message = message }
        var errorDescription: String? { message }
    }
}

private extension String {
    var nonEmpty: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    var nonEmptyLowercased: String? {
        nonEmpty?.lowercased()
    }
}
