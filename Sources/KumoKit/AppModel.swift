import Foundation
import SwiftUI

public enum AppRoute: String, CaseIterable, Identifiable, Sendable {
    case dashboard
    case nodes
    case routing
    case logs
    case settings

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .dashboard: "总览"
        case .nodes: "节点"
        case .routing: "分流"
        case .logs: "日志"
        case .settings: "设置"
        }
    }

    public var subtitle: String {
        switch self {
        case .dashboard: "连接与流量"
        case .nodes: "代理配置"
        case .routing: "规则与模式"
        case .logs: "核心活动"
        case .settings: "应用与诊断"
        }
    }

    public var systemImage: String {
        switch self {
        case .dashboard: "square.grid.2x2.fill"
        case .nodes: "point.3.connected.trianglepath.dotted"
        case .routing: "arrow.triangle.branch"
        case .logs: "text.alignleft"
        case .settings: "slider.horizontal.3"
        }
    }
}

public enum DomainListKind: String, Identifiable, Equatable, Sendable {
    case direct
    case proxy

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .direct: "始终直连的域名"
        case .proxy: "始终走代理的域名"
        }
    }

    public var caption: String {
        switch self {
        case .direct: "每行一个域名后缀，例如 example.cn"
        case .proxy: "适合需要强制走代理的境外服务，例如 openai.com"
        }
    }
}

public enum ModalRoute: Identifiable, Equatable {
    case addProfile(ProxyProfile)
    case editProfile(UUID)
    case importContent

    public var id: String {
        switch self {
        case let .addProfile(profile): "add-\(profile.id.uuidString)"
        case let .editProfile(id): "edit-\(id.uuidString)"
        case .importContent: "import"
        }
    }
}

public struct ToastMessage: Identifiable, Equatable {
    public let id: UUID
    public let text: String
    public let systemImage: String

    public init(text: String, systemImage: String = "checkmark") {
        self.id = UUID()
        self.text = text
        self.systemImage = systemImage
    }
}

@MainActor
public final class AppModel: ObservableObject {
    public static let historyLimit = 44
    public static let logLimit = 600

    @Published public private(set) var profiles: [ProxyProfile]
    @Published public private(set) var selectedProfileID: UUID?
    @Published public private(set) var settings: AppSettings

    @Published public private(set) var phase: TunnelPhase = .disconnected
    @Published public private(set) var traffic: TrafficSnapshot
    @Published public private(set) var logs: [LogEntry] = []
    @Published public private(set) var connectedAt: Date?
    @Published public private(set) var activeProfileID: UUID?
    @Published public private(set) var latencyByProfile: [UUID: Int] = [:]
    @Published public private(set) var pingingProfiles: Set<UUID> = []

    @Published public var route: AppRoute = .dashboard
    @Published public var modal: ModalRoute?
    @Published public var errorMessage: String?
    @Published public var toast: ToastMessage?

    private let store: KumoStore
    private let controller: TunnelControlling
    private var didBootstrap = false
    private var toastCounter = 0

    public init(
        store: KumoStore,
        controller: TunnelControlling,
        initialState: PersistedState? = nil
    ) {
        self.store = store
        self.controller = controller
        let state = initialState ?? store.load() ?? PersistedState()
        self.profiles = state.profiles
        self.settings = state.settings
        self.traffic = AppModel.emptyTraffic
        self.selectedProfileID = Self.resolvedSelection(
            state.selectedProfileID,
            profiles: state.profiles
        )
        self.configureController()
    }

    deinit {
        // Callback closures capture self weakly, so no teardown is needed here.
    }

    private static var emptyTraffic: TrafficSnapshot {
        TrafficSnapshot(
            uploadHistory: Array(repeating: 0, count: historyLimit),
            downloadHistory: Array(repeating: 0, count: historyLimit)
        )
    }

    private static func resolvedSelection(_ id: UUID?, profiles: [ProxyProfile]) -> UUID? {
        if let id, profiles.contains(where: { $0.id == id }) { return id }
        return profiles.first?.id
    }

    private func configureController() {
        controller.configure(
            TunnelCallbacks(
                phaseDidChange: { [weak self] phase, message in
                    self?.receive(phase: phase, message: message)
                },
                trafficDidUpdate: { [weak self] reading in
                    self?.receive(traffic: reading)
                },
                logsDidUpdate: { [weak self] entries in
                    self?.receive(logs: entries)
                },
                modeDidChange: { [weak self] mode in
                    self?.receive(mode: mode)
                },
                clientDidAttach: { [weak self] in
                    guard let self, self.phase.isConnected else { return }
                    Task { [weak self] in
                        await self?.controller.setMode(self?.settings.mode ?? .rule)
                    }
                }
            )
        )
    }

    // MARK: - Derived state

    public var selectedProfile: ProxyProfile? {
        guard let selectedProfileID else { return nil }
        return profiles.first(where: { $0.id == selectedProfileID })
    }

    public var activeProfile: ProxyProfile? {
        guard let activeProfileID else { return nil }
        return profiles.first(where: { $0.id == activeProfileID })
    }

    public var isConnected: Bool { phase == .connected }
    public var isBusy: Bool { phase.isBusy }

    public var currentDisplayProfile: ProxyProfile? {
        activeProfile ?? selectedProfile
    }

    /// Call after the app enters the foreground.
    public func bootstrap() async {
        guard !didBootstrap else { return }
        didBootstrap = true
        await controller.refreshStatus()
    }

    public func refreshTunnelState() async {
        await controller.refreshStatus()
    }

    // MARK: - Connection

    public func toggleConnection() {
        switch phase {
        case .disconnected:
            connect()
        case .connecting, .connected:
            disconnect()
        case .disconnecting:
            break
        }
    }

    public func connect() {
        guard phase == .disconnected else { return }
        guard let profile = selectedProfile else {
            route = .nodes
            showToast("先添加一个节点，再开始连接", systemImage: "plus.circle")
            return
        }
        if let error = profile.validationError {
            errorMessage = error
            route = .nodes
            return
        }
        do {
            let configuration = try SingBoxConfigBuilder.build(profile: profile, settings: settings)
            phase = .connecting
            activeProfileID = profile.id
            logs.removeAll()
            persist()
            Task { [weak self] in
                guard let self else { return }
                do {
                    try await controller.start(configuration: configuration)
                } catch {
                    self.phase = .disconnected
                    self.activeProfileID = nil
                    self.errorMessage = error.localizedDescription
                }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func disconnect() {
        guard phase == .connected || phase == .connecting else { return }
        phase = .disconnecting
        Task { [weak self] in
            await self?.controller.stop()
        }
    }

    public func setMode(_ mode: ProxyMode) {
        guard settings.mode != mode else {
            if phase.isConnected {
                Task { [weak self] in await self?.controller.setMode(mode) }
            }
            return
        }
        var next = settings
        next.mode = mode
        updateSettings(next, applyMode: true)
    }

    private func receive(phase newPhase: TunnelPhase, message: String?) {
        let previous = phase
        phase = newPhase
        switch newPhase {
        case .connecting:
            connectedAt = nil
            activeProfileID = selectedProfileID
            if let message, !message.isEmpty { errorMessage = message }
        case .connected:
            if connectedAt == nil { connectedAt = Date() }
            if activeProfileID == nil { activeProfileID = selectedProfileID }
            if previous != .connected { showToast("隧道已连接", systemImage: "checkmark.shield.fill") }
            let requestedMode = settings.mode
            Task { [weak self] in await self?.controller.setMode(requestedMode) }
        case .disconnecting:
            break
        case .disconnected:
            if previous != .disconnected {
                traffic = Self.emptyTraffic
                connectedAt = nil
                activeProfileID = nil
            }
            if let message, !message.isEmpty {
                errorMessage = message
            }
        }
    }

    private func receive(traffic reading: TrafficReading) {
        traffic.uploadRate = reading.uploadRate
        traffic.downloadRate = reading.downloadRate
        traffic.uploadTotal = reading.uploadTotal
        traffic.downloadTotal = reading.downloadTotal
        traffic.uploadHistory.append(reading.uploadRate)
        traffic.downloadHistory.append(reading.downloadRate)
        if traffic.uploadHistory.count > Self.historyLimit {
            traffic.uploadHistory.removeFirst(traffic.uploadHistory.count - Self.historyLimit)
        }
        if traffic.downloadHistory.count > Self.historyLimit {
            traffic.downloadHistory.removeFirst(traffic.downloadHistory.count - Self.historyLimit)
        }
    }

    private func receive(logs entries: [LogEntry]) {
        guard !entries.isEmpty else { return }
        logs.append(contentsOf: entries)
        if logs.count > Self.logLimit {
            logs.removeFirst(logs.count - Self.logLimit)
        }
    }

    private func receive(mode: ProxyMode?) {
        guard let mode, settings.mode != mode else { return }
        var next = settings
        next.mode = mode
        settings = next
        persist()
    }

    // MARK: - Settings

    public func updateSettings(_ newSettings: AppSettings, applyMode: Bool = false) {
        let previousMode = settings.mode
        settings = newSettings
        persist()
        if (applyMode || previousMode != newSettings.mode), phase.isConnected {
            let targetMode = newSettings.mode
            Task { [weak self] in
                await self?.controller.setMode(targetMode)
            }
        }
    }

    /// Used by domain list editors. Returns true when the list actually changed.
    @discardableResult
    public func updateDomainList(_ kind: DomainListKind, text: String) -> Bool {
        let normalized = [text].normalizedDomainList()
        var next = settings
        let old: [String]
        switch kind {
        case .direct:
            old = settings.customDirectDomains
            next.customDirectDomains = normalized
        case .proxy:
            old = settings.customProxyDomains
            next.customProxyDomains = normalized
        }
        guard old != normalized else { return false }
        updateSettings(next)
        return true
    }

    // MARK: - Profiles

    public func selectProfile(_ id: UUID) {
        guard phase.canSwitchProfile else {
            showToast("连接中或已连接，请先断开再切换节点", systemImage: "lock.fill")
            return
        }
        guard profiles.contains(where: { $0.id == id }) else { return }
        selectedProfileID = id
        persist()
    }

    @discardableResult
    public func saveProfile(_ rawProfile: ProxyProfile) -> Bool {
        var profile = rawProfile
        profile.normalize()
        if let error = profile.validationError {
            errorMessage = error
            return false
        }
        let wasActive = phase.isConnected && activeProfileID == profile.id
        if let index = profiles.firstIndex(where: { $0.id == profile.id }) {
            profiles[index] = profile
            if wasActive {
                showToast("节点已更新，重新连接后生效", systemImage: "arrow.clockwise")
            } else {
                showToast("已保存 \(profile.name)", systemImage: "checkmark")
            }
        } else {
            profiles.append(profile)
            if selectedProfileID == nil || phase.canSwitchProfile {
                selectedProfileID = profile.id
            }
            showToast("已添加 \(profile.name)", systemImage: "plus")
        }
        modal = nil
        persist()
        return true
    }

    public func deleteProfile(_ id: UUID) {
        if phase != .disconnected, activeProfileID == id {
            showToast("请先断开当前连接，再删除正在使用的节点", systemImage: "lock.fill")
            return
        }
        profiles.removeAll(where: { $0.id == id })
        latencyByProfile.removeValue(forKey: id)
        if selectedProfileID == id {
            selectedProfileID = profiles.first?.id
        }
        modal = nil
        persist()
        showToast("节点已删除", systemImage: "trash")
    }

    /// Adds already-parsed profiles, skips duplicates and invalid entries. Returns how many were added.
    @discardableResult
    public func addProfiles(_ incoming: [ProxyProfile]) -> Int {
        var existingKeys = Set(profiles.map(\.dedupeKey))
        var added = 0
        for raw in incoming {
            var profile = raw
            profile.normalize()
            guard profile.validationError == nil else { continue }
            guard existingKeys.insert(profile.dedupeKey).inserted else { continue }
            if profiles.contains(where: { $0.id == profile.id }) {
                profile.id = UUID()
            }
            profiles.append(profile)
            added += 1
        }
        if selectedProfileID == nil, let first = profiles.first {
            selectedProfileID = first.id
        }
        if added > 0 { persist() }
        return added
    }

    /// Downloads a subscription URL. Parsing is deliberately separate so ImportView can show a preview.
    public func fetchSubscription(_ rawURL: String) async throws -> (text: String, sourceName: String) {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = url.host, !host.isEmpty else {
            throw KumoError.importFailed("请输入有效的 http(s) 订阅链接")
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 20)
        request.setValue("Kumo/1.0 (iPadOS)", forHTTPHeaderField: "User-Agent")
        request.setValue("*/*", forHTTPHeaderField: "Accept")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw KumoError.importFailed("订阅服务器返回 HTTP \(http.statusCode)")
            }
            guard data.count <= 8 * 1024 * 1024 else {
                throw KumoError.importFailed("订阅内容超过 8 MB，已停止下载")
            }
            let text = String(data: data, encoding: .utf8)
                ?? String(data: data, encoding: .unicode)
                ?? ""
            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw KumoError.importFailed("订阅内容为空，或不是 UTF-8 文本")
            }
            return (text, host)
        } catch let error as KumoError {
            throw error
        } catch {
            throw KumoError.importFailed("下载失败：\(error.localizedDescription)")
        }
    }

    // MARK: - Latency

    public func ping(_ profile: ProxyProfile) {
        guard !pingingProfiles.contains(profile.id) else { return }
        guard let error = profile.validationError else {
            pingingProfiles.insert(profile.id)
            Task { [weak self] in
                let latency = await LatencyProbe.tcpLatency(host: profile.host, port: profile.port, timeout: 3)
                guard let self else { return }
                self.pingingProfiles.remove(profile.id)
                if let latency {
                    self.latencyByProfile[profile.id] = latency
                } else {
                    self.latencyByProfile.removeValue(forKey: profile.id)
                    self.showToast("无法在 3 秒内连到 \(profile.host):\(profile.port)", systemImage: "wifi.exclamationmark")
                }
            }
            return
        }
        errorMessage = error
    }

    // MARK: - Logs & toast

    public func clearLogs() {
        logs.removeAll()
        Task { [weak self] in await self?.controller.clearLogs() }
    }

    public func showToast(_ text: String, systemImage: String = "checkmark") {
        toastCounter += 1
        let counter = toastCounter
        let message = ToastMessage(text: text, systemImage: systemImage)
        toast = message
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            guard let self, self.toastCounter == counter, self.toast?.id == message.id else { return }
            self.toast = nil
        }
    }

    public func dismissModal() {
        modal = nil
    }

    public func openAddProfile() {
        modal = .addProfile(ProxyProfile(name: "新节点", proto: .socks5, host: "", port: 1080))
    }

    public func openMiyaProfile() {
        modal = .addProfile(ProxyProfile.miyaTemplate())
    }

    public func openImport() {
        modal = .importContent
    }

    private func persist() {
        let state = PersistedState(
            profiles: profiles,
            selectedProfileID: selectedProfileID,
            settings: settings
        )
        do {
            try store.save(state)
        } catch {
            // A failed local write should not crash the tunnel. Surface it once next to the UI.
            errorMessage = "本地保存失败：\(error.localizedDescription)"
        }
    }

    // MARK: - Preview fixture

    /// Deterministic, clearly-labelled demo state used by the macOS preview and README captures.
    public static func preview(phase: TunnelPhase = .connected, route: AppRoute = .dashboard) -> AppModel {
        let miya = ProxyProfile(
            id: UUID(uuidString: "11111111-1111-4111-8111-111111111111")!,
            name: "Miya IP · 住宅",
            proto: .socks5,
            host: "203.0.113.24",
            port: 1080,
            username: "miya_demo",
            password: "demo-password",
            cipher: "",
            source: "Miya IP"
        )
        let tokyo = ProxyProfile(
            id: UUID(uuidString: "22222222-2222-4222-8222-222222222222")!,
            name: "东京 · Hikari",
            proto: .vmess,
            host: "jp.example.net",
            port: 443,
            uuid: "7f0a5be6-0a3a-4e1c-9f6c-3a0f5d6a2b11",
            cipher: "auto",
            transport: .ws,
            path: "/relay",
            hostHeader: "jp.example.net",
            tls: true,
            sni: "jp.example.net"
        )
        let singapore = ProxyProfile(
            id: UUID(uuidString: "33333333-3333-4333-8333-333333333333")!,
            name: "新加坡 · Edge",
            proto: .vless,
            host: "sg.example.net",
            port: 443,
            uuid: "9bd9e25a-14f6-4d07-9f4e-3d7a3f1b9c22",
            flow: "xtls-rprx-vision",
            cipher: "auto",
            tls: true,
            sni: "sg.example.net",
            fingerprint: "chrome",
            reality: true,
            realityPublicKey: "MIGHAgEAMBMGByqGSM49AgEGCCqGSM49AwEHBG0wawIBAQQg000000000000000000000000000000000000000000",
            realityShortID: "a1b2c3d4"
        )
        let losAngeles = ProxyProfile(
            id: UUID(uuidString: "44444444-4444-4444-8444-444444444444")!,
            name: "洛杉矶 · Relay",
            proto: .trojan,
            host: "us.example.net",
            port: 443,
            password: "demo-trojan-password",
            tls: true,
            sni: "us.example.net"
        )
        let hongKong = ProxyProfile(
            id: UUID(uuidString: "55555555-5555-4555-8555-555555555555")!,
            name: "香港 · Direct",
            proto: .http,
            host: "hk.example.net",
            port: 8443,
            username: "kumo",
            password: "demo",
            cipher: "",
            tls: true,
            sni: "hk.example.net",
            fingerprint: ""
        )
        let profiles = [miya, tokyo, singapore, losAngeles, hongKong]
        var settings = AppSettings()
        settings.mode = .rule
        settings.onboardingComplete = true
        let state = PersistedState(
            profiles: profiles,
            selectedProfileID: miya.id,
            settings: settings
        )
        let model = AppModel(
            store: KumoStore.temporary(name: "fixture-\(UUID().uuidString)"),
            controller: PreviewTunnelController(),
            initialState: state
        )
        model.applyPreviewState(phase: phase, route: route, profiles: profiles, activeID: miya.id)
        return model
    }

    private func applyPreviewState(
        phase: TunnelPhase,
        route: AppRoute,
        profiles: [ProxyProfile],
        activeID: UUID
    ) {
        self.phase = phase
        self.route = route
        self.activeProfileID = phase == .connected ? activeID : nil
        self.connectedAt = phase == .connected ? Date().addingTimeInterval(-4897) : nil
        let now = Date()
        if phase == .connected {
            let downloadHistory = PreviewSamples.downloadHistory
            let uploadHistory = PreviewSamples.uploadHistory
            self.traffic = TrafficSnapshot(
                uploadRate: uploadHistory.last ?? 0,
                downloadRate: downloadHistory.last ?? 0,
                uploadTotal: 9_820_000,
                downloadTotal: 84_500_000,
                uploadHistory: uploadHistory,
                downloadHistory: downloadHistory
            )
            self.latencyByProfile = [
                profiles[0].id: 68,
                profiles[1].id: 112,
                profiles[2].id: 89,
                profiles[3].id: 184,
                profiles[4].id: 42,
            ]
            self.logs = [
                LogEntry(date: now.addingTimeInterval(-16), level: .info, message: "sing-box \(SingBoxConfigBuilder.engineVersion) started, mode=Rule"),
                LogEntry(date: now.addingTimeInterval(-15), level: .info, message: "tun-in: listening on utun, route table ready"),
                LogEntry(date: now.addingTimeInterval(-14), level: .info, message: "outbound/proxy: connected to 203.0.113.24:1080 (SOCKS5)"),
                LogEntry(date: now.addingTimeInterval(-11), level: .debug, message: "dns-direct: lookup www.apple.com → 17.253.144.10"),
                LogEntry(date: now.addingTimeInterval(-8), level: .info, message: "router: domain_suffix=apple.com → proxy"),
                LogEntry(date: now.addingTimeInterval(-7), level: .debug, message: "router: ip_is_private → direct"),
                LogEntry(date: now.addingTimeInterval(-4), level: .info, message: "outbound/proxy: tunnel health check ok, 68 ms"),
                LogEntry(date: now.addingTimeInterval(-1), level: .debug, message: "cache: stored 7 DNS records (ttl 120s)"),
            ]
        } else {
            self.logs = [
                LogEntry(date: now.addingTimeInterval(-3), level: .info, message: "sing-box \(SingBoxConfigBuilder.engineVersion) ready, waiting for connection"),
            ]
        }
    }
}

private enum PreviewSamples {
    static let downloadHistory: [Double] = [
        420_000, 610_000, 880_000, 1_250_000, 1_900_000, 2_750_000, 3_400_000, 2_800_000,
        1_950_000, 2_400_000, 3_100_000, 4_250_000, 3_700_000, 2_950_000, 2_300_000, 2_700_000,
        3_850_000, 4_900_000, 5_350_000, 4_600_000, 3_950_000, 3_200_000, 2_900_000, 3_550_000,
        4_100_000, 4_850_000, 5_600_000, 4_300_000, 3_700_000, 2_800_000, 2_150_000, 2_650_000,
        3_450_000, 4_050_000, 4_550_000, 5_250_000, 4_800_000, 3_900_000, 3_450_000, 3_850_000,
        4_600_000, 4_200_000, 3_850_000, 4_300_000,
    ]
    static let uploadHistory: [Double] = [
        60_000, 85_000, 130_000, 160_000, 220_000, 280_000, 310_000, 350_000, 240_000, 190_000,
        260_000, 330_000, 390_000, 360_000, 300_000, 250_000, 280_000, 345_000, 410_000, 450_000,
        420_000, 370_000, 320_000, 300_000, 350_000, 395_000, 460_000, 510_000, 430_000, 360_000,
        300_000, 260_000, 310_000, 345_000, 390_000, 420_000, 475_000, 430_000, 380_000, 340_000,
        360_000, 405_000, 370_000, 396_000,
    ]
}
