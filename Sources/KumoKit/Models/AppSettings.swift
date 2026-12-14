import Foundation

public enum ProxyMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case rule = "Rule"
    case global = "Global"
    case direct = "Direct"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .rule: "规则"
        case .global: "全局"
        case .direct: "直连"
        }
    }

    public var detail: String {
        switch self {
        case .rule: "局域网与常用国内站点直连，其余走代理"
        case .global: "除局域网外，所有流量都经过当前节点"
        case .direct: "不经过代理，只建立 VPN 隧道"
        }
    }

    public var systemImage: String {
        switch self {
        case .rule: "arrow.triangle.branch"
        case .global: "globe.americas.fill"
        case .direct: "arrow.right"
        }
    }
}

public struct AppSettings: Codable, Equatable, Sendable {
    public var mode: ProxyMode
    public var bypassLAN: Bool
    public var smartChinaDirect: Bool
    public var blockAds: Bool
    public var customDirectDomains: [String]
    public var customProxyDomains: [String]
    public var directDNS: String
    public var remoteDNS: String
    public var onboardingComplete: Bool

    public init(
        mode: ProxyMode = .rule,
        bypassLAN: Bool = true,
        smartChinaDirect: Bool = true,
        blockAds: Bool = true,
        customDirectDomains: [String] = [],
        customProxyDomains: [String] = [],
        directDNS: String = "223.5.5.5",
        remoteDNS: String = "1.1.1.1",
        onboardingComplete: Bool = false
    ) {
        self.mode = mode
        self.bypassLAN = bypassLAN
        self.smartChinaDirect = smartChinaDirect
        self.blockAds = blockAds
        self.customDirectDomains = customDirectDomains
        self.customProxyDomains = customProxyDomains
        self.directDNS = directDNS
        self.remoteDNS = remoteDNS
        self.onboardingComplete = onboardingComplete
    }
}

public struct PersistedState: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var profiles: [ProxyProfile]
    public var selectedProfileID: UUID?
    public var settings: AppSettings

    public init(
        schemaVersion: Int = 1,
        profiles: [ProxyProfile] = [],
        selectedProfileID: UUID? = nil,
        settings: AppSettings = AppSettings()
    ) {
        self.schemaVersion = schemaVersion
        self.profiles = profiles
        self.selectedProfileID = selectedProfileID
        self.settings = settings
    }
}
