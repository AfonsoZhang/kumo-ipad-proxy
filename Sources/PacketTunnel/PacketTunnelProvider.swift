import Foundation
import KumoKit
import Libbox
import NetworkExtension
import os

/// Runs inside the Network Extension process. Libbox owns the TUN fd and the proxy
/// engine; this class boots it, chooses the saved configuration and exposes a localhost
/// command server for the app.
final class PacketTunnelProvider: NEPacketTunnelProvider {
    private static let logger = Logger(subsystem: "app.kumo.relay.PacketTunnel", category: "provider")

    private lazy var platformInterface = TunnelPlatformInterface(provider: self)
    private var commandServer: LibboxCommandServer?

    override func startTunnel(options: [String: NSObject]? = nil) async throws {
        guard let groupURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: KumoConstants.appGroupIdentifier
        ) else {
            throw providerError("无法打开 App Group 容器。请确认主 App 与 PacketTunnel 使用同一个 App Group。")
        }

        let configuration = try resolveConfiguration(options: options, groupURL: groupURL)
        let secret = try resolveCommandSecret(options: options, groupURL: groupURL)
        let port = (options?["commandServerPort"] as? NSNumber)?.int32Value ?? KumoConstants.commandPort

        let runtime = groupURL.appendingPathComponent("KumoRuntime", isDirectory: true)
        let working = runtime.appendingPathComponent("working", isDirectory: true)
        let temp = FileManager.default.temporaryDirectory
            .appendingPathComponent("KumoRuntime-\(UUID().uuidString)", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: runtime, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: working, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        } catch {
            throw providerError("无法创建扩展运行目录：\(error.localizedDescription)")
        }

        let setup = LibboxSetupOptions()
        setup.basePath = runtime.path
        setup.workingPath = working.path
        setup.tempPath = temp.path
        setup.logMaxLines = 2000
        setup.debug = false
        setup.appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        setup.appMarketingVersion = Bundle.main.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ) as? String ?? "1.0"
        setup.platformMetadata = "{}"
        setup.commandServerListenPort = port
        setup.commandServerSecret = secret

        var error: NSError?
        guard LibboxSetup(setup, &error), error == nil else {
            throw providerError("sing-box 初始化失败：\(error?.localizedDescription ?? "未知错误")")
        }

        guard let server = LibboxNewCommandServer(platformInterface, platformInterface, &error),
              error == nil else {
            throw providerError("无法创建命令服务：\(error?.localizedDescription ?? "未知错误")")
        }
        commandServer = server

        do {
            try server.start()
        } catch {
            commandServer = nil
            server.close()
            throw providerError("命令服务启动失败：\(error.localizedDescription)")
        }

        let override = LibboxOverrideOptions()
        do {
            try server.startOrReloadService(configuration, options: override)
        } catch {
            try? server.closeService()
            server.close()
            commandServer = nil
            throw providerError("sing-box 启动失败：\(error.localizedDescription)")
        }
        Self.logger.info("Kumo tunnel started; config \(configuration.utf8.count, privacy: .public) bytes")
    }

    override func stopTunnel(with reason: NEProviderStopReason) async {
        if let server = commandServer {
            try? server.closeService()
            server.close()
        }
        commandServer = nil
        platformInterface.reset()
        Self.logger.info("Kumo tunnel stopped, reason \(reason.rawValue, privacy: .public)")
    }

    // MARK: - Configuration fallback

    private func resolveConfiguration(options: [String: NSObject]?, groupURL: URL) throws -> String {
        if let content = options?["configContent"] as? String, !content.isEmpty {
            return content
        }
        // Fallback for a system restart of the extension without options: rebuild the
        // selected profile from the App Group state. This keeps the tunnel recoverable.
        let store = KumoStore(fileURL: groupURL.appendingPathComponent(KumoConstants.stateFileName))
        if let state = store.load() {
            let selected = state.profiles.first(where: { $0.id == state.selectedProfileID }) ?? state.profiles.first
            if let selected {
                return try SingBoxConfigBuilder.build(profile: selected, settings: state.settings)
            }
        }
        throw providerError("没有可用的节点配置。请重新打开 Kumo 并连接一次。")
    }

    private func resolveCommandSecret(options: [String: NSObject]?, groupURL: URL) throws -> String {
        if let secret = options?["commandServerSecret"] as? String, !secret.isEmpty {
            return secret
        }
        let file = groupURL.appendingPathComponent(KumoConstants.commandSecretFileName)
        if let secret = try? String(contentsOf: file, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !secret.isEmpty {
            return secret
        }
        throw providerError("缺少本机控制凭据。请重新打开 Kumo 并连接一次。")
    }

    private func providerError(_ message: String) -> NSError {
        NSError(
            domain: "app.kumo.relay.PacketTunnel",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: message]
        )
    }
}
