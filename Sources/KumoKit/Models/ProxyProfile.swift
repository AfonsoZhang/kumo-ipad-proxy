import Foundation

/// A single proxy endpoint. One profile maps to one sing-box outbound named `proxy`.
public struct ProxyProfile: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var proto: ProxyProtocol
    public var host: String
    public var port: Int

    // Username / password protocols and Shadowsocks / Trojan / Hysteria2 passwords.
    public var username: String
    public var password: String

    // VMess / VLESS
    public var uuid: String
    public var alterID: Int
    public var flow: String

    // Shadowsocks method, or VMess security (auto by default).
    public var cipher: String

    // Transports
    public var transport: TransportKind
    public var path: String
    public var hostHeader: String
    public var serviceName: String

    // TLS
    public var tls: Bool
    public var sni: String
    public var allowInsecure: Bool
    public var fingerprint: String
    public var reality: Bool
    public var realityPublicKey: String
    public var realityShortID: String

    // Hysteria2
    public var obfs: String
    public var obfsPassword: String

    public var createdAt: Date
    public var source: String

    public init(
        id: UUID = UUID(),
        name: String,
        proto: ProxyProtocol,
        host: String,
        port: Int,
        username: String = "",
        password: String = "",
        uuid: String = "",
        alterID: Int = 0,
        flow: String = "",
        cipher: String = "aes-256-gcm",
        transport: TransportKind = .tcp,
        path: String = "",
        hostHeader: String = "",
        serviceName: String = "",
        tls: Bool = false,
        sni: String = "",
        allowInsecure: Bool = false,
        fingerprint: String = "chrome",
        reality: Bool = false,
        realityPublicKey: String = "",
        realityShortID: String = "",
        obfs: String = "",
        obfsPassword: String = "",
        createdAt: Date = Date(),
        source: String = ""
    ) {
        self.id = id
        self.name = name
        self.proto = proto
        self.host = host
        self.port = port
        self.username = username
        self.password = password
        self.uuid = uuid
        self.alterID = alterID
        self.flow = flow
        self.cipher = cipher
        self.transport = transport
        self.path = path
        self.hostHeader = hostHeader
        self.serviceName = serviceName
        self.tls = tls
        self.sni = sni
        self.allowInsecure = allowInsecure
        self.fingerprint = fingerprint
        self.reality = reality
        self.realityPublicKey = realityPublicKey
        self.realityShortID = realityShortID
        self.obfs = obfs
        self.obfsPassword = obfsPassword
        self.createdAt = createdAt
        self.source = source
    }

    public var displayAddress: String {
        let trimmedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedHost.contains(":") && !trimmedHost.hasPrefix("[") {
            return "[\(trimmedHost)]:\(port)"
        }
        return "\(trimmedHost):\(port)"
    }

    public var effectiveTLS: Bool {
        tls || reality || proto == .hysteria2
    }

    public var effectiveSNI: String {
        let value = sni.trimmingCharacters(in: .whitespacesAndNewlines)
        if !value.isEmpty { return value }
        let valueHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        // An IP is legal as server_name, but a hostname is the better fallback.
        return valueHost
    }

    /// A short description for cards.
    public var subtitle: String {
        switch proto {
        case .socks5, .http:
            return "\(proto.title) · \(displayAddress)"
        case .shadowsocks:
            return "\(proto.title) · \(cipher.isEmpty ? "未设置加密" : cipher)"
        case .vmess, .vless, .trojan:
            let transportTitle = transport == .tcp ? "" : " · \(transport.title)"
            return "\(proto.title)\(transportTitle)\(effectiveTLS ? " · TLS" : "")"
        case .hysteria2:
            return "\(proto.title)\(obfs.isEmpty ? "" : " · \(obfs)") · QUIC"
        }
    }

    /// Stable key used to avoid importing the same endpoint twice.
    public var dedupeKey: String {
        [
            proto.rawValue,
            host.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
            String(port),
            uuid.lowercased(),
            username,
            password,
            cipher.lowercased(),
        ].joined(separator: "|")
    }

    /// Returns a user-facing message when the profile cannot be compiled into a config.
    public var validationError: String? {
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "请为节点起一个名字"
        }
        let trimmedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedHost.isEmpty {
            return "请填写服务器 IP 或域名"
        }
        if trimmedHost.contains(where: { $0.isWhitespace }) ||
            trimmedHost.contains("/") || trimmedHost.contains("@") ||
            trimmedHost.contains("?") || trimmedHost.contains("#") {
            return "服务器地址格式不正确，请只填写 IP 或域名"
        }
        if (1...65535).contains(port) == false {
            return "端口需要在 1–65535 之间"
        }
        switch proto {
        case .socks5, .http:
            break
        case .shadowsocks:
            if cipher.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return "请填写 Shadowsocks 加密方式"
            }
            if password.isEmpty { return "请填写 Shadowsocks 密码" }
        case .vmess, .vless:
            if UUID(uuidString: uuid) == nil {
                return "请填写有效的 UUID（形如 123e4567-e89b-12d3-a456-426614174000）"
            }
            if proto == .vless && reality {
                if realityPublicKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return "REALITY 需要填写公钥（pbk）"
                }
                if effectiveSNI.isEmpty {
                    return "REALITY 需要填写 SNI"
                }
            }
        case .trojan:
            if password.isEmpty { return "请填写 Trojan 密码" }
        case .hysteria2:
            if password.isEmpty { return "请填写 Hysteria2 密码" }
            if !obfs.isEmpty && obfsPassword.isEmpty {
                return "启用混淆后需要填写混淆密码"
            }
        }
        if proto.usesTransport && transport == .grpc {
            if serviceName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                path.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return "gRPC 需要填写 service name"
            }
        }
        if proto.usesTransport && transport == .ws {
            if path.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return "WebSocket 需要填写路径，例如 /ws"
            }
        }
        if reality && !proto.allowsReality {
            // Parsers never set this for other protocols; guard against manual data.
            return "当前协议不支持 REALITY"
        }
        return nil
    }

    public var isValid: Bool { validationError == nil }

    public mutating func normalize() {
        name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        host = host.trimmingCharacters(in: .whitespacesAndNewlines)
        username = username.trimmingCharacters(in: .whitespacesAndNewlines)
        uuid = uuid.trimmingCharacters(in: .whitespacesAndNewlines)
        sni = sni.trimmingCharacters(in: .whitespacesAndNewlines)
        flow = flow.trimmingCharacters(in: .whitespacesAndNewlines)
        fingerprint = fingerprint.trimmingCharacters(in: .whitespacesAndNewlines)
        realityPublicKey = realityPublicKey.trimmingCharacters(in: .whitespacesAndNewlines)
        realityShortID = realityShortID.trimmingCharacters(in: .whitespacesAndNewlines)
        path = path.trimmingCharacters(in: .whitespacesAndNewlines)
        hostHeader = hostHeader.trimmingCharacters(in: .whitespacesAndNewlines)
        serviceName = serviceName.trimmingCharacters(in: .whitespacesAndNewlines)
        obfs = obfs.trimmingCharacters(in: .whitespacesAndNewlines)
        if transport == .ws && path.isEmpty { path = "/" }
        if transport == .ws && !path.hasPrefix("/") { path = "/" + path }
        if transport == .grpc && serviceName.isEmpty { serviceName = path }
        if proto == .socks5 || proto == .http { tls = proto == .http ? tls : false }
    }

    /// A Miya-IP-flavoured starting point for the add sheet. Never pretends to be preseeded credentials.
    public static func miyaTemplate() -> ProxyProfile {
        ProxyProfile(
            name: "Miya IP",
            proto: .socks5,
            host: "",
            port: 1080
        )
    }
}
