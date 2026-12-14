import Foundation
import Libbox
import KumoKit
import NetworkExtension

/// The real tunnel controller. It owns the `NETunnelProviderManager`, starts the packet
/// tunnel with a generated sing-box configuration and talks to the extension's local
/// command server (127.0.0.1) for logs, traffic and live clash-mode changes.
@MainActor
final class TunnelController: NSObject, TunnelControlling {
    private var callbacks: TunnelCallbacks?
    private var manager: NETunnelProviderManager?
    private var statusObserver: NSObjectProtocol?
    private var currentPhase: TunnelPhase = .disconnected

    private var commandClient: LibboxCommandClient?
    private var commandRelay: CommandClientRelay?
    private var pendingClient: LibboxCommandClient?
    private var isAttachingClient = false
    private var attachAttempts = 0
    private var pendingMode: ProxyMode?
    private var lastClientError: String?

    override init() {
        super.init()
    }

    deinit {
        if let statusObserver {
            NotificationCenter.default.removeObserver(statusObserver)
        }
    }

    func configure(_ callbacks: TunnelCallbacks) {
        self.callbacks = callbacks
    }

    // MARK: - Status

    func refreshStatus() async {
        installStatusObserverIfNeeded()
        do {
            if let manager = try await loadExistingManager() {
                self.manager = manager
                let status = manager.connection.status
                apply(status: status, notify: currentPhase != map(status))
            } else {
                if currentPhase != .disconnected {
                    currentPhase = .disconnected
                    callbacks?.phaseDidChange(.disconnected, nil)
                }
            }
        } catch {
            // A missing or not-yet-approved VPN configuration is a normal state, not an error
            // to show while the user has not pressed Connect.
            callbacks?.logsDidUpdate([
                LogEntry(level: .warn, message: "VPN 状态读取失败：\(error.localizedDescription)")
            ])
        }
    }

    private func installStatusObserverIfNeeded() {
        guard statusObserver == nil else { return }
        statusObserver = NotificationCenter.default.addObserver(
            forName: Notification.Name.NEVPNStatusDidChange,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let status = (notification.object as? NEVPNConnection)?.status
            Task { @MainActor [weak self] in
                guard let self else { return }
                if let status {
                    self.apply(status: status, notify: true)
                } else {
                    await self.refreshStatus()
                }
            }
        }
    }

    private func map(_ status: NEVPNStatus) -> TunnelPhase {
        switch status {
        case .connected: .connected
        case .connecting, .reasserting: .connecting
        case .disconnecting: .disconnecting
        case .disconnected, .invalid: .disconnected
        @unknown default: .disconnected
        }
    }

    private func apply(status: NEVPNStatus, notify: Bool) {
        let newPhase = map(status)
        let previousPhase = currentPhase
        if notify || newPhase != currentPhase {
            currentPhase = newPhase
            callbacks?.phaseDidChange(newPhase, nil)
        } else {
            currentPhase = newPhase
        }
        if newPhase == .connected && previousPhase != .connected {
            attachAttempts = 0
        }
        switch newPhase {
        case .connected:
            attachCommandClientIfNeeded()
        case .disconnected:
            pendingMode = nil
            disposeCommandClient()
        case .connecting, .disconnecting:
            break
        }
    }

    // MARK: - Manager

    private func loadExistingManager() async throws -> NETunnelProviderManager? {
        let managers = try await loadAllManagers()
        return managers.first { manager in
            guard let proton = manager.protocolConfiguration as? NETunnelProviderProtocol else { return false }
            return proton.providerBundleIdentifier == KumoConstants.tunnelBundleIdentifier
        }
    }

    private func loadAllManagers() async throws -> [NETunnelProviderManager] {
        try await withCheckedThrowingContinuation { continuation in
            NETunnelProviderManager.loadAllFromPreferences { managers, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: managers ?? [])
                }
            }
        }
    }

    private func saveAndLoad(_ manager: NETunnelProviderManager) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            manager.saveToPreferences { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: ())
                }
            }
        }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            manager.loadFromPreferences { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: ())
                }
            }
        }
    }

    private func makeOrLoadManager() async throws -> NETunnelProviderManager {
        if let manager {
            return manager
        }
        if let existing = try await loadExistingManager() {
            manager = existing
            return existing
        }
        let manager = NETunnelProviderManager()
        let proto = NETunnelProviderProtocol()
        proto.providerBundleIdentifier = KumoConstants.tunnelBundleIdentifier
        proto.serverAddress = "Kumo"
        proto.providerConfiguration = [:]
        manager.protocolConfiguration = proto
        manager.localizedDescription = "Kumo Tunnel"
        manager.isEnabled = true
        self.manager = manager
        return manager
    }

    // MARK: - Starting / stopping

    func start(configuration: String) async throws {
        installStatusObserverIfNeeded()
        guard let groupURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: KumoConstants.appGroupIdentifier
        ) else {
            throw KumoError.tunnelUnavailable
        }

        let secret = try commandSecret(in: groupURL)
        let manager = try await makeOrLoadManager()
        guard let proto = manager.protocolConfiguration as? NETunnelProviderProtocol else {
            throw KumoError.tunnelUnavailable
        }
        proto.providerBundleIdentifier = KumoConstants.tunnelBundleIdentifier
        proto.serverAddress = "Kumo"
        proto.providerConfiguration = [:]
        manager.protocolConfiguration = proto
        manager.localizedDescription = "Kumo Tunnel"
        manager.isEnabled = true
        manager.isOnDemandEnabled = false

        disposeCommandClient()
        do {
            try await saveAndLoad(manager)
        } catch {
            throw mapPermissionError(error)
        }
        guard let session = manager.connection as? NETunnelProviderSession else {
            throw KumoError.tunnelUnavailable
        }

        let options: [String: NSObject] = [
            "configContent": configuration as NSString,
            "commandServerPort": NSNumber(value: KumoConstants.commandPort),
            "commandServerSecret": secret as NSString,
            "locale": Locale.current.identifier as NSString,
        ]
        currentPhase = .connecting
        callbacks?.phaseDidChange(.connecting, nil)
        do {
            try session.startVPNTunnel(options: options)
        } catch {
            currentPhase = .disconnected
            callbacks?.phaseDidChange(.disconnected, error.localizedDescription)
            throw mapPermissionError(error)
        }
    }

    func stop() async {
        guard let session = manager?.connection as? NETunnelProviderSession else {
            currentPhase = .disconnected
            callbacks?.phaseDidChange(.disconnected, nil)
            return
        }
        session.stopVPNTunnel()
    }

    private func mapPermissionError(_ error: Error) -> Error {
        let nsError = error as NSError
        if nsError.domain == NEVPNErrorDomain,
           NEVPNError.Code(rawValue: nsError.code) == .configurationReadWriteFailed {
            return KumoError.permissionRequired
        }
        return error
    }

    private func commandSecret(in groupURL: URL) throws -> String {
        let url = groupURL.appendingPathComponent(KumoConstants.commandSecretFileName)
        if let existing = try? String(contentsOf: url, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !existing.isEmpty {
            return existing
        }
        let secret = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        do {
            try secret.write(to: url, atomically: true, encoding: .utf8)
            return secret
        } catch {
            throw KumoError.importFailed("无法在 App Group 中创建控制凭据：\(error.localizedDescription)")
        }
    }

    // MARK: - Command client

    private func attachCommandClientIfNeeded() {
        guard commandClient == nil, !isAttachingClient else { return }
        guard let groupURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: KumoConstants.appGroupIdentifier
        ), let secret = try? commandSecret(in: groupURL) else {
            reportClientFailure("无法读取 App Group 控制凭据")
            return
        }

        let options = LibboxCommandClientOptions()
        options.statusInterval = Int64(NSEC_PER_SEC)
        options.addCommand(LibboxCommandStatus)
        options.addCommand(LibboxCommandLog)
        options.addCommand(LibboxCommandClashMode)

        let remote = LibboxRemoteConnectionOptions()
        remote.url = "http://127.0.0.1:\(KumoConstants.commandPort)"
        remote.secret = secret

        let relay = CommandClientRelay(controller: self)
        var error: NSError?
        guard let client = LibboxNewRemoteCommandClient(relay, options, remote, &error), error == nil else {
            reportClientFailure(error?.localizedDescription ?? "无法创建命令客户端")
            scheduleClientRetry()
            return
        }

        commandRelay = relay
        pendingClient = client
        isAttachingClient = true
        lastClientError = nil

        DispatchQueue.global(qos: .userInitiated).async { [weak client] in
            do {
                try client?.connect()
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.isAttachingClient = false
                    self.pendingClient = nil
                    guard self.currentPhase == .connected else {
                        try? client?.disconnect()
                        return
                    }
                    self.attachAttempts = 0
                    self.commandClient = client
                    self.applyPendingMode()
                    self.callbacks?.clientDidAttach()
                }
            } catch {
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.isAttachingClient = false
                    self.pendingClient = nil
                    self.reportClientFailure(error.localizedDescription)
                    self.scheduleClientRetry()
                }
            }
        }
    }

    private func scheduleClientRetry() {
        guard currentPhase == .connected, commandClient == nil, attachAttempts < 4 else { return }
        attachAttempts += 1
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard let self, self.currentPhase == .connected, self.commandClient == nil else { return }
            self.attachCommandClientIfNeeded()
        }
    }

    private func applyPendingMode() {
        guard let client = commandClient, let mode = pendingMode else { return }
        do {
            try client.setClashMode(mode.rawValue)
            pendingMode = nil
        } catch {
            reportClientFailure(error.localizedDescription)
        }
    }

    private func reportClientFailure(_ message: String) {
        guard lastClientError != message else { return }
        lastClientError = message
        callbacks?.logsDidUpdate([
            LogEntry(level: .warn, message: "控制通道暂未就绪：\(message)")
        ])
    }

    private func disposeCommandClient() {
        pendingClient = nil
        isAttachingClient = false
        if let commandClient {
            try? commandClient.disconnect()
        }
        commandClient = nil
        commandRelay = nil
        if currentPhase == .connected {
            scheduleClientRetry()
        }
    }

    func setMode(_ mode: ProxyMode) async {
        guard currentPhase == .connected, let client = commandClient else {
            pendingMode = mode
            return
        }
        do {
            try client.setClashMode(mode.rawValue)
            pendingMode = nil
        } catch {
            pendingMode = mode
            reportClientFailure(error.localizedDescription)
        }
    }

    func clearLogs() async {
        if let client = commandClient {
            try? client.clearLogs()
        }
    }

    // MARK: - Relay entry points (main actor)

    fileprivate func clientConnected() {
        // Some libbox versions call connected before connect() returns; the successful
        // connect() continuation is the authoritative point where commandClient is stored.
    }

    fileprivate func clientMode(mode: String?) {
        guard let mode, let parsed = ProxyMode(rawValue: mode) else { return }
        callbacks?.modeDidChange(parsed)
    }

    fileprivate func clientDisconnected(message: String?) {
        if let message, !message.isEmpty {
            reportClientFailure(message)
        }
        commandClient = nil
        commandRelay = nil
    }

    fileprivate func clientLogs(_ entries: [LogEntry]) {
        callbacks?.logsDidUpdate(entries)
    }

    fileprivate func clientTraffic(_ reading: TrafficReading) {
        callbacks?.trafficDidUpdate(reading)
    }
}

// MARK: - Libbox callbacks

private final class CommandClientRelay: NSObject, LibboxCommandClientHandlerProtocol, @unchecked Sendable {
    private weak var controller: TunnelController?

    init(controller: TunnelController) {
        self.controller = controller
    }

    func connected() {
        Task { @MainActor [weak controller] in
            controller?.clientConnected()
        }
    }

    func disconnected(_ message: String?) {
        Task { @MainActor [weak controller] in
            controller?.clientDisconnected(message: message)
        }
    }

    func setDefaultLogLevel(_ level: Int32) {}
    func clearLogs() {}

    func writeLogs(_ messageList: (any LibboxLogIteratorProtocol)?) {
        guard let messageList else { return }
        var entries: [LogEntry] = []
        while messageList.hasNext() {
            guard let entry = messageList.next() else { continue }
            let level = LogLevel(rawValue: Int(entry.level)) ?? .info
            entries.append(LogEntry(level: level, message: entry.message))
        }
        guard !entries.isEmpty else { return }
        Task { @MainActor [weak controller] in
            controller?.clientLogs(entries)
        }
    }

    func writeStatus(_ message: LibboxStatusMessage?) {
        guard let message else { return }
        let reading = TrafficReading(
            uploadRate: Double(message.uplink),
            downloadRate: Double(message.downlink),
            uploadTotal: message.uplinkTotal,
            downloadTotal: message.downlinkTotal
        )
        Task { @MainActor [weak controller] in
            controller?.clientTraffic(reading)
        }
    }

    func initializeClashMode(
        _ modeList: (any LibboxStringIteratorProtocol)?,
        currentMode: String?
    ) {
        Task { @MainActor [weak controller] in
            controller?.clientMode(mode: currentMode)
        }
    }

    func updateClashMode(_ newMode: String?) {
        Task { @MainActor [weak controller] in
            controller?.clientMode(mode: newMode)
        }
    }

    func writeGroups(_ groups: (any LibboxOutboundGroupIteratorProtocol)?) {}
    func writeOutbounds(_ message: (any LibboxOutboundGroupItemIteratorProtocol)?) {}
    func write(_ events: LibboxConnectionEvents?) {}
}
