import Foundation

/// The proxy protocols Kumo can turn into a sing-box outbound.
public enum ProxyProtocol: String, Codable, CaseIterable, Identifiable, Sendable {
    case socks5
    case http
    case shadowsocks
    case vmess
    case vless
    case trojan
    case hysteria2

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .socks5: "SOCKS5"
        case .http: "HTTP"
        case .shadowsocks: "Shadowsocks"
        case .vmess: "VMess"
        case .vless: "VLESS"
        case .trojan: "Trojan"
        case .hysteria2: "Hysteria2"
        }
    }

    public var shortCode: String {
        switch self {
        case .socks5: "S5"
        case .http: "H"
        case .shadowsocks: "SS"
        case .vmess: "VM"
        case .vless: "VL"
        case .trojan: "TJ"
        case .hysteria2: "H2"
        }
    }

    public var summary: String {
        switch self {
        case .socks5: "通用 SOCKS5 上游，适合 Miya IP 等住宅代理"
        case .http: "HTTP / HTTPS CONNECT 代理"
        case .shadowsocks: "轻量、广泛兼容的加密代理"
        case .vmess: "V2Ray 经典协议，支持 WS / gRPC"
        case .vless: "新一代 V2Ray 协议，支持 REALITY"
        case .trojan: "以 TLS 伪装的代理协议"
        case .hysteria2: "基于 QUIC 的高速代理协议"
        }
    }

    public var systemImage: String {
        switch self {
        case .socks5: "point.3.connected.trianglepath.dotted"
        case .http: "globe"
        case .shadowsocks: "lock.shield"
        case .vmess: "bolt.horizontal"
        case .vless: "sparkles"
        case .trojan: "shield.lefthalf.filled"
        case .hysteria2: "wind"
        }
    }

    public var defaultPort: Int {
        switch self {
        case .socks5: 1080
        case .http: 8080
        case .shadowsocks: 8388
        case .vmess, .vless, .trojan, .hysteria2: 443
        }
    }

    /// Protocols whose manual editor should show the transport / TLS section.
    public var usesTransport: Bool {
        switch self {
        case .vmess, .vless, .trojan: true
        default: false
        }
    }

    public var requiresUUID: Bool {
        self == .vmess || self == .vless
    }

    public var requiresPassword: Bool {
        self == .shadowsocks || self == .trojan || self == .hysteria2
    }

    public var requiresCipher: Bool {
        self == .shadowsocks
    }

    public var allowsReality: Bool {
        self == .vless
    }
}

public enum TransportKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case tcp
    case ws
    case grpc
    case http

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .tcp: "TCP"
        case .ws: "WebSocket"
        case .grpc: "gRPC"
        case .http: "HTTP/2"
        }
    }
}
