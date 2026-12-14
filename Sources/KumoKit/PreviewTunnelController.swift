import Foundation

/// Drives a realistic connection lifecycle in the macOS design preview. It never touches
/// Network Extension, so the UI can be rendered and clicked without a VPN profile.
@MainActor
public final class PreviewTunnelController: TunnelControlling {
    private var callbacks: TunnelCallbacks?
    private var state: TunnelPhase = .disconnected
    private var trafficTask: Task<Void, Never>?
    private var connectTask: Task<Void, Never>?
    private var upTotal: Int64 = 0
    private var downTotal: Int64 = 0
    private var tick = 0

    public init() {}

    public func configure(_ callbacks: TunnelCallbacks) {
        self.callbacks = callbacks
    }

    public func refreshStatus() async {
        callbacks?.phaseDidChange(state, nil)
    }

    public func start(configuration: String) async throws {
        guard state == .disconnected else { return }
        state = .connecting
        callbacks?.phaseDidChange(.connecting, nil)
        upTotal = 0
        downTotal = 0
        tick = 0
        connectTask?.cancel()
        connectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 800_000_000)
            guard let self, !Task.isCancelled, self.state == .connecting else { return }
            self.state = .connected
            self.callbacks?.phaseDidChange(.connected, nil)
            self.callbacks?.logsDidUpdate([
                LogEntry(level: .info, message: "preview: sing-box \(SingBoxConfigBuilder.engineVersion) started, mode=Rule"),
                LogEntry(level: .info, message: "preview: tun-in ready, route table installed"),
                LogEntry(level: .debug, message: "preview: outbound/proxy dialed successfully"),
            ])
            self.beginTraffic()
        }
    }

    public func stop() async {
        connectTask?.cancel()
        trafficTask?.cancel()
        trafficTask = nil
        state = .disconnecting
        callbacks?.phaseDidChange(.disconnecting, nil)
        try? await Task.sleep(nanoseconds: 350_000_000)
        state = .disconnected
        callbacks?.phaseDidChange(.disconnected, nil)
        callbacks?.logsDidUpdate([
            LogEntry(level: .info, message: "preview: service stopped")
        ])
    }

    public func setMode(_ mode: ProxyMode) async {
        guard state == .connected else { return }
        callbacks?.modeDidChange(mode)
    }

    public func clearLogs() async {}

    private func beginTraffic() {
        trafficTask?.cancel()
        trafficTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard let self, !Task.isCancelled, self.state == .connected else { return }
                self.tick += 1
                let phase = Double(self.tick)
                let down = 2_800_000 + 1_400_000 * sin(phase / 2.1) + 420_000 * sin(phase / 5.3)
                let up = 290_000 + 120_000 * sin(phase / 1.7) + 35_000 * sin(phase / 4.1)
                self.upTotal += Int64(up)
                self.downTotal += Int64(down)
                self.callbacks?.trafficDidUpdate(
                    TrafficReading(
                        uploadRate: max(0, up),
                        downloadRate: max(0, down),
                        uploadTotal: self.upTotal,
                        downloadTotal: self.downTotal
                    )
                )
            }
        }
    }
}
