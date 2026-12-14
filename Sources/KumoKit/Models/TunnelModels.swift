import Foundation

public enum TunnelPhase: Equatable, Sendable {
    case disconnected
    case connecting
    case connected
    case disconnecting

    public var title: String {
        switch self {
        case .disconnected: "未连接"
        case .connecting: "正在连接"
        case .connected: "已连接"
        case .disconnecting: "正在断开"
        }
    }

    public var isConnected: Bool { self == .connected }
    public var isBusy: Bool { self == .connecting || self == .disconnecting }
    public var canSwitchProfile: Bool { self == .disconnected }
}

/// A rate sample from the extension. AppModel turns these into rolling history graphs.
public struct TrafficReading: Equatable, Sendable {
    public var uploadRate: Double
    public var downloadRate: Double
    public var uploadTotal: Int64
    public var downloadTotal: Int64

    public init(
        uploadRate: Double = 0,
        downloadRate: Double = 0,
        uploadTotal: Int64 = 0,
        downloadTotal: Int64 = 0
    ) {
        self.uploadRate = uploadRate
        self.downloadRate = downloadRate
        self.uploadTotal = uploadTotal
        self.downloadTotal = downloadTotal
    }
}

public struct TrafficSnapshot: Equatable, Sendable {
    public var uploadRate: Double
    public var downloadRate: Double
    public var uploadTotal: Int64
    public var downloadTotal: Int64
    public var uploadHistory: [Double]
    public var downloadHistory: [Double]

    public init(
        uploadRate: Double = 0,
        downloadRate: Double = 0,
        uploadTotal: Int64 = 0,
        downloadTotal: Int64 = 0,
        uploadHistory: [Double] = [],
        downloadHistory: [Double] = []
    ) {
        self.uploadRate = uploadRate
        self.downloadRate = downloadRate
        self.uploadTotal = uploadTotal
        self.downloadTotal = downloadTotal
        self.uploadHistory = uploadHistory
        self.downloadHistory = downloadHistory
    }
}

public enum LogLevel: Int, Codable, CaseIterable, Identifiable, Sendable {
    case error = 2
    case warn = 3
    case info = 4
    case debug = 5
    case trace = 6

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .error: "ERROR"
        case .warn: "WARN"
        case .info: "INFO"
        case .debug: "DEBUG"
        case .trace: "TRACE"
        }
    }
}

public struct LogEntry: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let date: Date
    public let level: LogLevel
    public let message: String

    public init(id: UUID = UUID(), date: Date = Date(), level: LogLevel, message: String) {
        self.id = id
        self.date = date
        self.level = level
        self.message = message
    }
}

public enum KumoError: LocalizedError, Equatable, Sendable {
    case noProfile
    case invalidProfile(String)
    case invalidConfiguration(String)
    case tunnelUnavailable
    case permissionRequired
    case commandClientUnavailable(String)
    case importFailed(String)

    public var errorDescription: String? {
        switch self {
        case .noProfile:
            "还没有可用的节点。请先添加 Miya IP 或导入一个代理。"
        case let .invalidProfile(message):
            message
        case let .invalidConfiguration(message):
            "配置无法通过校验：\(message)"
        case .tunnelUnavailable:
            "无法创建 VPN 隧道。请检查 Network Extension 权限与签名配置。"
        case .permissionRequired:
            "需要允许 Kumo 添加 VPN 配置。请到「设置 › VPN 与设备管理」中允许。"
        case let .commandClientUnavailable(message):
            "无法连接到隧道控制服务：\(message)"
        case let .importFailed(message):
            message
        }
    }
}
