import Foundation

/// Event callbacks delivered on the main actor by a tunnel controller.
@MainActor
public struct TunnelCallbacks {
    public var phaseDidChange: (TunnelPhase, String?) -> Void
    public var trafficDidUpdate: (TrafficReading) -> Void
    public var logsDidUpdate: ([LogEntry]) -> Void
    public var modeDidChange: (ProxyMode?) -> Void
    public var clientDidAttach: () -> Void

    public init(
        phaseDidChange: @escaping (TunnelPhase, String?) -> Void,
        trafficDidUpdate: @escaping (TrafficReading) -> Void,
        logsDidUpdate: @escaping ([LogEntry]) -> Void,
        modeDidChange: @escaping (ProxyMode?) -> Void,
        clientDidAttach: @escaping () -> Void
    ) {
        self.phaseDidChange = phaseDidChange
        self.trafficDidUpdate = trafficDidUpdate
        self.logsDidUpdate = logsDidUpdate
        self.modeDidChange = modeDidChange
        self.clientDidAttach = clientDidAttach
    }
}

/// The UI only knows this protocol. The app target supplies the Network Extension + Libbox
/// implementation; previews and tests can use `PreviewTunnelController` instead.
@MainActor
public protocol TunnelControlling: AnyObject {
    func configure(_ callbacks: TunnelCallbacks)
    func refreshStatus() async
    func start(configuration: String) async throws
    func stop() async
    func setMode(_ mode: ProxyMode) async
    func clearLogs() async
}
