import Foundation

public enum ProxyLinkError: LocalizedError, Equatable {
    case unsupportedScheme(String)
    case malformed(String)
    case missingField(String)
    case unsupported(String)

    public var errorDescription: String? {
        switch self {
        case let .unsupportedScheme(scheme):
            "不支持的链接类型：\(scheme)"
        case let .malformed(detail):
            "链接格式不正确：\(detail)"
        case let .missingField(field):
            "链接缺少字段：\(field)"
        case let .unsupported(detail):
            "暂不支持：\(detail)"
        }
    }
}

/// Parses the common v2rayN / Clash share-link formats into a `ProxyProfile`.
public enum ProxyLinkParser {
    public static func parse(_ input: String) throws -> ProxyProfile {
        let link = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !link.isEmpty else { throw ProxyLinkError.malformed("链接为空") }
        guard let schemeEnd = link.range(of: "://") else {
            if let quick = parseQuickHostLine(link) { return quick }
            throw ProxyLinkError.unsupportedScheme("纯文本")
        }
        let scheme = String(link[..<schemeEnd.lowerBound]).lowercased()

        switch scheme {
        case "vless":
            return try parseVLESS(link)
        case "vmess":
            return try parseVMess(link)
        case "trojan":
            return try parseTrojan(link)
        case "ss":
            return try parseShadowsocks(link)
        case "hysteria2", "hy2":
            return try parseHysteria2(link)
        case "socks", "socks5", "socks5h":
            return try parseSOCKS(link, scheme: scheme)
        case "http", "https":
            return try parseHTTP(link, scheme: scheme)
        default:
            throw ProxyLinkError.unsupportedScheme(scheme)
        }
    }

    /// `host:port` and `host:port:username:password`, a very common way proxy sellers hand out endpoints.
    public static func parseQuickHostLine(_ input: String) -> ProxyProfile? {
        let line = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.contains("://"), !line.contains("/"), !line.contains("@") else { return nil }
        let parts = line.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2 || parts.count == 4,
              let port = Int(parts[1]), (1...65535).contains(port),
              !parts[0].isEmpty else { return nil }
        let host = parts[0].trimmingCharacters(in: CharacterSet(charactersIn: "[] "))
        var profile = ProxyProfile(
            name: "SOCKS5 · \(host)",
            proto: .socks5,
            host: host,
            port: port,
            username: parts.count == 4 ? parts[2] : "",
            password: parts.count == 4 ? parts[3] : "",
            cipher: ""
        )
        profile.normalize()
        return profile
    }

    // MARK: - URL helpers

    private static func components(_ link: String) throws -> (URLComponents, [String: String]) {
        guard let components = URLComponents(string: link) else {
            throw ProxyLinkError.malformed("无法解析 URL")
        }
        var query: [String: String] = [:]
        for item in components.queryItems ?? [] {
            let key = item.name.lowercased()
            if query[key] == nil {
                query[key] = item.value ?? ""
            }
        }
        return (components, query)
    }

    private static func decoded(_ value: String?) -> String {
        guard let value else { return "" }
        return value.removingPercentEncoding ?? value
    }

    private static func boolValue(_ value: String?) -> Bool {
        guard let value else { return false }
        return ["1", "true", "yes", "on"].contains(value.lowercased())
    }

    private static func fragmentName(_ components: URLComponents) -> String {
        let raw = decoded(components.fragment).trimmingCharacters(in: .whitespacesAndNewlines)
        return raw.isEmpty ? "" : raw
    }

    private static func hostAndPort(_ components: URLComponents, fallbackPort: Int = 443) throws -> (String, Int) {
        guard let host = components.host, !host.isEmpty else {
            throw ProxyLinkError.missingField("server")
        }
        let port = components.port ?? fallbackPort
        guard (1...65535).contains(port) else {
            throw ProxyLinkError.malformed("端口超出范围")
        }
        return (host, port)
    }

    private static func transport(from raw: String, serviceName: String, path: String) throws -> TransportKind {
        switch raw.lowercased() {
        case "", "tcp", "raw":
            return .tcp
        case "ws", "websocket":
            return .ws
        case "grpc", "gun":
            return .grpc
        case "http", "h2":
            return .http
        case "xhttp", "splithttp":
            throw ProxyLinkError.unsupported("XHTTP 传输（请改用 sing-box 配置导入）")
        default:
            throw ProxyLinkError.unsupported("传输类型 \(raw)")
        }
    }

    private static func defaultName(_ proto: ProxyProtocol, host: String, port: Int) -> String {
        "\(proto.title) · \(host):\(port)"
    }

    // MARK: - VLESS

    private static func parseVLESS(_ link: String) throws -> ProxyProfile {
        let (components, query) = try components(link)
        guard let uuid = components.user?.trimmingCharacters(in: .whitespacesAndNewlines), !uuid.isEmpty else {
            throw ProxyLinkError.missingField("uuid")
        }
        guard UUID(uuidString: uuid) != nil else {
            throw ProxyLinkError.malformed("VLESS UUID 无效")
        }
        let (host, port) = try hostAndPort(components)
        let security = (query["security"] ?? "").lowercased()
        let reality = security == "reality"
        let tlsOn = reality || security == "tls" || security == "xtls"
        let type = query["type"] ?? "tcp"
        let path = decoded(query["path"])
        let serviceName = decoded(query["servicename"] ?? query["service_name"] ?? (type.lowercased() == "grpc" ? path : ""))
        let transport = try transport(from: type, serviceName: serviceName, path: path)
        let sni = decoded(query["sni"] ?? query["peer"] ?? "")
        let fp = decoded(query["fp"] ?? query["fingerprint"] ?? (reality ? "chrome" : ""))
        let flow = decoded(query["flow"] ?? "")

        var profile = ProxyProfile(
            name: fragmentName(components).isEmpty ? defaultName(.vless, host: host, port: port) : fragmentName(components),
            proto: .vless,
            host: host,
            port: port,
            uuid: uuid,
            flow: flow,
            cipher: "auto",
            transport: transport,
            path: path,
            hostHeader: decoded(query["host"] ?? ""),
            serviceName: serviceName,
            tls: tlsOn,
            sni: sni.isEmpty ? host : sni,
            allowInsecure: boolValue(query["allowinsecure"] ?? query["insecure"] ?? query["skip-cert-verify"]),
            fingerprint: fp,
            reality: reality,
            realityPublicKey: decoded(query["pbk"] ?? query["publickey"] ?? ""),
            realityShortID: decoded(query["sid"] ?? query["shortid"] ?? "")
        )
        if transport == .ws && profile.path.isEmpty { profile.path = "/" }
        profile.normalize()
        return profile
    }

    // MARK: - VMess

    private static func parseVMess(_ link: String) throws -> ProxyProfile {
        guard let schemeEnd = link.range(of: "://") else { throw ProxyLinkError.malformed("VMess 链接") }
        let payload = String(link[schemeEnd.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard let data = decodeBase64(payload), let object = try? JSONSerialization.jsonObject(with: data),
              let json = object as? [String: Any] else {
            throw ProxyLinkError.malformed("VMess 内容不是有效的 Base64 JSON")
        }
        let host = string(json["add"])
        guard !host.isEmpty else { throw ProxyLinkError.missingField("add") }
        let port = Int(string(json["port"])) ?? 443
        guard (1...65535).contains(port) else { throw ProxyLinkError.malformed("端口超出范围") }
        let uuid = string(json["id"])
        guard UUID(uuidString: uuid) != nil else { throw ProxyLinkError.malformed("VMess UUID 无效") }
        let type = string(json["net"]).isEmpty ? "tcp" : string(json["net"])
        let rawPath = string(json["path"])
        let headerHost = string(json["host"])
        let transport = try transport(from: type, serviceName: rawPath, path: rawPath)
        let tlsValue = string(json["tls"]).lowercased()
        let tlsOn = tlsValue == "tls" || tlsValue == "reality"
        let sni = string(json["sni"])
        let cipher = string(json["scy"]).isEmpty ? "auto" : string(json["scy"])
        let name = string(json["ps"]).isEmpty ? defaultName(.vmess, host: host, port: port) : string(json["ps"])

        var profile = ProxyProfile(
            name: name,
            proto: .vmess,
            host: host,
            port: port,
            uuid: uuid,
            alterID: Int(string(json["aid"])) ?? 0,
            cipher: cipher,
            transport: transport,
            path: rawPath,
            hostHeader: headerHost,
            serviceName: transport == .grpc ? rawPath : "",
            tls: tlsOn,
            sni: sni.isEmpty ? host : sni,
            allowInsecure: boolLike(json["allowInsecure"] ?? json["skip-cert-verify"]),
            fingerprint: tlsOn ? "chrome" : ""
        )
        if transport == .ws && profile.path.isEmpty { profile.path = "/" }
        profile.normalize()
        return profile
    }

    // MARK: - Trojan

    private static func parseTrojan(_ link: String) throws -> ProxyProfile {
        let (components, query) = try components(link)
        let password = decoded(components.user)
        guard !password.isEmpty else { throw ProxyLinkError.missingField("password") }
        let (host, port) = try hostAndPort(components)
        let security = (query["security"] ?? "tls").lowercased()
        let tlsOn = security != "none"
        let reality = security == "reality"
        let type = query["type"] ?? "tcp"
        let path = decoded(query["path"])
        let serviceName = decoded(query["servicename"] ?? (type.lowercased() == "grpc" ? path : ""))
        let transport = try transport(from: type, serviceName: serviceName, path: path)
        let sni = decoded(query["sni"] ?? query["peer"] ?? "")

        var profile = ProxyProfile(
            name: fragmentName(components).isEmpty ? defaultName(.trojan, host: host, port: port) : fragmentName(components),
            proto: .trojan,
            host: host,
            port: port,
            password: password,
            cipher: "auto",
            transport: transport,
            path: path,
            hostHeader: decoded(query["host"] ?? ""),
            serviceName: serviceName,
            tls: tlsOn,
            sni: sni.isEmpty ? host : sni,
            allowInsecure: boolValue(query["allowinsecure"] ?? query["insecure"] ?? query["skip-cert-verify"]),
            fingerprint: decoded(query["fp"] ?? (tlsOn ? "chrome" : "")),
            reality: reality,
            realityPublicKey: decoded(query["pbk"] ?? ""),
            realityShortID: decoded(query["sid"] ?? "")
        )
        if transport == .ws && profile.path.isEmpty { profile.path = "/" }
        if reality { profile.tls = true }
        profile.normalize()
        return profile
    }

    // MARK: - Shadowsocks

    private static func parseShadowsocks(_ link: String) throws -> ProxyProfile {
        guard let schemeEnd = link.range(of: "://") else { throw ProxyLinkError.malformed("SS 链接") }
        var body = String(link[schemeEnd.upperBound...])
        var name = ""
        if let hash = body.firstIndex(of: "#") {
            name = decode(String(body[body.index(after: hash)...])).trimmingCharacters(in: .whitespacesAndNewlines)
            body = String(body[..<hash])
        }
        if let question = body.firstIndex(of: "?") {
            let query = String(body[body.index(after: question)...]).lowercased()
            if query.contains("plugin=") && !query.contains("plugin=none") {
                throw ProxyLinkError.unsupported("Shadowsocks SIP003 插件")
            }
            body = String(body[..<question])
        }
        body = body.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))

        var credentials = ""
        var endpoint = ""
        if let at = body.lastIndex(of: "@") {
            let userPart = String(body[..<at])
            endpoint = String(body[body.index(after: at)...])
            let percentDecoded = decode(userPart)
            if percentDecoded.contains(":") {
                credentials = percentDecoded
            } else if let decoded = decodeBase64(userPart).flatMap({ String(data: $0, encoding: .utf8) }),
                      decoded.contains(":") {
                credentials = decoded
            } else {
                throw ProxyLinkError.malformed("无法读取 Shadowsocks 凭据")
            }
        } else {
            guard let data = decodeBase64(body),
                  let decoded = String(data: data, encoding: .utf8),
                  let at = decoded.lastIndex(of: "@") else {
                throw ProxyLinkError.malformed("旧版 Shadowsocks 链接解码失败")
            }
            credentials = String(decoded[..<at])
            endpoint = String(decoded[decoded.index(after: at)...])
        }
        guard let colon = credentials.firstIndex(of: ":") else {
            throw ProxyLinkError.malformed("缺少加密方式或密码")
        }
        let method = String(credentials[..<colon])
        let password = String(credentials[credentials.index(after: colon)...])
        guard !method.isEmpty else { throw ProxyLinkError.missingField("method") }
        guard !password.isEmpty else { throw ProxyLinkError.missingField("password") }
        let (host, port) = try splitHostPort(endpoint)

        var profile = ProxyProfile(
            name: name.isEmpty ? defaultName(.shadowsocks, host: host, port: port) : name,
            proto: .shadowsocks,
            host: host,
            port: port,
            password: password,
            cipher: method
        )
        profile.normalize()
        return profile
    }

    // MARK: - Hysteria2

    private static func parseHysteria2(_ link: String) throws -> ProxyProfile {
        let (components, query) = try components(link)
        let (host, port) = try hostAndPort(components, fallbackPort: 443)
        let password = decoded(components.user).isEmpty ? decoded(query["auth"]) : decoded(components.user)
        guard !password.isEmpty else { throw ProxyLinkError.missingField("password") }
        let obfs = decoded(query["obfs"] ?? "")
        let obfsPassword = decoded(query["obfs-password"] ?? query["obfspassword"] ?? "")
        let sni = decoded(query["sni"] ?? query["peer"] ?? "")
        var profile = ProxyProfile(
            name: fragmentName(components).isEmpty ? defaultName(.hysteria2, host: host, port: port) : fragmentName(components),
            proto: .hysteria2,
            host: host,
            port: port,
            password: password,
            cipher: "auto",
            tls: true,
            sni: sni.isEmpty ? host : sni,
            allowInsecure: boolValue(query["insecure"] ?? query["allowinsecure"]),
            obfs: obfs,
            obfsPassword: obfsPassword
        )
        profile.normalize()
        return profile
    }

    // MARK: - SOCKS / HTTP

    private static func parseSOCKS(_ link: String, scheme: String) throws -> ProxyProfile {
        let (components, _) = try components(link)
        let (host, port) = try hostAndPort(components, fallbackPort: 1080)
        var user = decoded(components.user)
        var password = decoded(components.password)
        if password.isEmpty, user.contains(":") {
            let parts = user.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            user = String(parts[0])
            password = parts.count > 1 ? String(parts[1]) : ""
        } else if password.isEmpty, !user.isEmpty, !user.contains(":"),
                  let decoded = decodeBase64(user).flatMap({ String(data: $0, encoding: .utf8) }),
                  decoded.contains(":") {
            let parts = decoded.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            user = String(parts[0])
            password = parts.count > 1 ? String(parts[1]) : ""
        }
        var profile = ProxyProfile(
            name: fragmentName(components).isEmpty ? defaultName(.socks5, host: host, port: port) : fragmentName(components),
            proto: .socks5,
            host: host,
            port: port,
            username: user,
            password: password,
            cipher: ""
        )
        profile.tls = false
        profile.normalize()
        return profile
    }

    private static func parseHTTP(_ link: String, scheme: String) throws -> ProxyProfile {
        let (components, _) = try components(link)
        let (host, port) = try hostAndPort(components, fallbackPort: scheme == "https" ? 443 : 8080)
        let user = decoded(components.user)
        let password = decoded(components.password)
        var profile = ProxyProfile(
            name: fragmentName(components).isEmpty ? defaultName(.http, host: host, port: port) : fragmentName(components),
            proto: .http,
            host: host,
            port: port,
            username: user,
            password: password,
            cipher: "",
            tls: scheme == "https",
            sni: host,
            fingerprint: ""
        )
        profile.normalize()
        return profile
    }

    // MARK: - Scalar helpers

    private static func splitHostPort(_ raw: String) throws -> (String, Int) {
        let value = raw.trimmingCharacters(in: CharacterSet(charactersIn: " /"))
        if value.hasPrefix("[") {
            guard let close = value.firstIndex(of: "]") else { throw ProxyLinkError.malformed("IPv6 地址未闭合") }
            let host = String(value[value.index(after: value.startIndex)..<close])
            let remainder = value[value.index(after: close)...]
            guard remainder.hasPrefix(":"), let port = Int(remainder.dropFirst()) else {
                throw ProxyLinkError.malformed("端口无效")
            }
            return (host, port)
        }
        guard let colon = value.lastIndex(of: ":"), let port = Int(value[value.index(after: colon)...]) else {
            throw ProxyLinkError.malformed("缺少有效端口")
        }
        let host = String(value[..<colon])
        guard !host.isEmpty else { throw ProxyLinkError.missingField("server") }
        return (host, port)
    }

    private static func string(_ value: Any?) -> String {
        switch value {
        case let value as String:
            return value.trimmingCharacters(in: .whitespacesAndNewlines)
        case let value as NSNumber:
            return value.stringValue
        default:
            return ""
        }
    }

    private static func boolLike(_ value: Any?) -> Bool {
        if let value = value as? Bool { return value }
        if let value = value as? NSNumber { return value.boolValue }
        return boolValue(value as? String)
    }

    private static func decode(_ value: String) -> String {
        value.removingPercentEncoding ?? value
    }

    static func decodeBase64(_ value: String) -> Data? {
        var cleaned = value
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
            .components(separatedBy: .whitespacesAndNewlines)
            .joined()
        while cleaned.count % 4 != 0 { cleaned += "=" }
        return Data(base64Encoded: cleaned, options: [.ignoreUnknownCharacters])
    }
}
