import Foundation
import Network

/// A lightweight TCP reachability measurement. It is displayed as "TCP 延迟", not as
/// an end-to-end proxy URL test, so a reachable port is never oversold as a working proxy.
public enum LatencyProbe {
    public static func tcpLatency(host: String, port: Int, timeout: TimeInterval = 3) async -> Int? {
        let trimmed = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let rawPort = UInt16(exactly: port),
              let endpointPort = NWEndpoint.Port(rawValue: rawPort) else { return nil }
        let started = DispatchTime.now().uptimeNanoseconds
        return await withCheckedContinuation { continuation in
            let queue = DispatchQueue(label: "app.kumo.latency-probe")
            let gate = ProbeGate(continuation: continuation)
            let connection = NWConnection(host: NWEndpoint.Host(trimmed), port: endpointPort, using: .tcp)
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    let elapsed = Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000
                    gate.finish(Int(elapsed.rounded()))
                    connection.cancel()
                case .failed, .waiting:
                    gate.finish(nil)
                    connection.cancel()
                default:
                    break
                }
            }
            connection.start(queue: queue)
            queue.asyncAfter(deadline: .now() + timeout) {
                gate.finish(nil)
                connection.cancel()
            }
        }
    }
}

private final class ProbeGate {
    private let lock = NSLock()
    private var finished = false
    private var continuation: CheckedContinuation<Int?, Never>?

    init(continuation: CheckedContinuation<Int?, Never>) {
        self.continuation = continuation
    }

    func finish(_ value: Int?) {
        lock.lock()
        guard !finished else {
            lock.unlock()
            return
        }
        finished = true
        let continuation = continuation
        self.continuation = nil
        lock.unlock()
        continuation?.resume(returning: value)
    }
}
