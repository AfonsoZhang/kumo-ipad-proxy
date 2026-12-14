import Foundation
import Libbox
import Network
import NetworkExtension
import os

/// The bridge between libbox's Go runtime and NetworkExtension. Libbox asks this object
/// to open the TUN, report the active interface, and exposes the command server handlers.
final class TunnelPlatformInterface: NSObject, LibboxPlatformInterfaceProtocol, LibboxCommandServerHandlerProtocol {
    private static let logger = Logger(subsystem: "app.kumo.relay.PacketTunnel", category: "platform")

    private weak var provider: PacketTunnelProvider?
    private var networkSettings: NEPacketTunnelNetworkSettings?
    private var nwMonitor: NWPathMonitor?
    private var lastNetworkPath: String?

    init(provider: PacketTunnelProvider) {
        self.provider = provider
    }

    func reset() {
        nwMonitor?.cancel()
        nwMonitor = nil
        lastNetworkPath = nil
        networkSettings = nil
    }

    // MARK: - TUN

    func openTun(_ options: (any LibboxTunOptionsProtocol)?, ret0_: UnsafeMutablePointer<Int32>?) throws {
        guard let options else { throw unsupported("Nil TUN options") }
        guard let ret0_ else { throw unsupported("Nil TUN file descriptor pointer") }
        guard let provider = provider else { throw unsupported("Tunnel provider deallocated") }

        let settings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: "127.0.0.1")
        settings.mtu = NSNumber(value: options.getMTU())

        var ipv4Addresses: [String] = []
        var ipv4Masks: [String] = []
        if let iterator = options.getInet4Address() {
            while iterator.hasNext() {
                guard let prefix = iterator.next() else { continue }
                ipv4Addresses.append(prefix.address())
                ipv4Masks.append(prefix.mask())
            }
        }

        var ipv6Addresses: [String] = []
        var ipv6Prefixes: [NSNumber] = []
        if let iterator = options.getInet6Address() {
            while iterator.hasNext() {
                guard let prefix = iterator.next() else { continue }
                ipv6Addresses.append(prefix.address())
                ipv6Prefixes.append(NSNumber(value: prefix.prefix()))
            }
        }

        if options.getAutoRoute() {
            var dnsSettings: NEDNSSettings?
            if let mode = options.getDNSMode()?.value, mode != LibboxDNSModeDisabled {
                if let iterator = try? options.getDNSServerAddress() {
                    var servers: [String] = []
                    while iterator.hasNext() {
                        servers.append(iterator.next())
                    }
                    if !servers.isEmpty {
                        dnsSettings = NEDNSSettings(servers: servers)
                    }
                }
            }

            if !ipv4Addresses.isEmpty {
                let ipv4 = NEIPv4Settings(addresses: ipv4Addresses, subnetMasks: ipv4Masks)
                var routes: [NEIPv4Route] = []
                if let iterator = options.getInet4RouteAddress() {
                    while iterator.hasNext() {
                        guard let prefix = iterator.next() else { continue }
                        routes.append(
                            NEIPv4Route(
                                destinationAddress: prefix.address(),
                                subnetMask: prefix.mask()
                            )
                        )
                    }
                }
                if routes.isEmpty { routes.append(NEIPv4Route.default()) }
                var excluded: [NEIPv4Route] = []
                if let iterator = options.getInet4RouteExcludeAddress() {
                    while iterator.hasNext() {
                        guard let prefix = iterator.next() else { continue }
                        excluded.append(
                            NEIPv4Route(
                                destinationAddress: prefix.address(),
                                subnetMask: prefix.mask()
                            )
                        )
                    }
                }
                ipv4.includedRoutes = routes
                ipv4.excludedRoutes = excluded
                settings.ipv4Settings = ipv4
            }

            if !ipv6Addresses.isEmpty {
                let ipv6 = NEIPv6Settings(addresses: ipv6Addresses, networkPrefixLengths: ipv6Prefixes)
                var routes: [NEIPv6Route] = []
                if let iterator = options.getInet6RouteAddress() {
                    while iterator.hasNext() {
                        guard let prefix = iterator.next() else { continue }
                        routes.append(
                            NEIPv6Route(
                                destinationAddress: prefix.address(),
                                networkPrefixLength: NSNumber(value: prefix.prefix())
                            )
                        )
                    }
                }
                if routes.isEmpty { routes.append(NEIPv6Route.default()) }
                var excluded: [NEIPv6Route] = []
                if let iterator = options.getInet6RouteExcludeAddress() {
                    while iterator.hasNext() {
                        guard let prefix = iterator.next() else { continue }
                        excluded.append(
                            NEIPv6Route(
                                destinationAddress: prefix.address(),
                                networkPrefixLength: NSNumber(value: prefix.prefix())
                            )
                        )
                    }
                }
                ipv6.includedRoutes = routes
                ipv6.excludedRoutes = excluded
                settings.ipv6Settings = ipv6
            }

            if let dnsSettings {
                settings.dnsSettings = dnsSettings
            }
        } else {
            if !ipv4Addresses.isEmpty {
                let ipv4 = NEIPv4Settings(addresses: ipv4Addresses, subnetMasks: ipv4Masks)
                ipv4.includedRoutes = []
                settings.ipv4Settings = ipv4
            }
            if !ipv6Addresses.isEmpty {
                settings.ipv6Settings = NEIPv6Settings(
                    addresses: ipv6Addresses,
                    networkPrefixLengths: ipv6Prefixes
                )
            }
        }

        if options.isHTTPProxyEnabled() {
            let proxy = NEProxySettings()
            let server = NEProxyServer(
                address: options.getHTTPProxyServer(),
                port: Int(options.getHTTPProxyServerPort())
            )
            proxy.httpServer = server
            proxy.httpsServer = server
            proxy.httpEnabled = true
            proxy.httpsEnabled = true
            if let iterator = options.getHTTPProxyBypassDomain() {
                var bypass: [String] = []
                while iterator.hasNext() { bypass.append(iterator.next()) }
                if !bypass.isEmpty { proxy.exceptionList = bypass }
            }
            if let iterator = options.getHTTPProxyMatchDomain() {
                var match: [String] = []
                while iterator.hasNext() { match.append(iterator.next()) }
                if !match.isEmpty { proxy.matchDomains = match }
            }
            settings.proxySettings = proxy
        }

        networkSettings = settings
        let semaphore = DispatchSemaphore(value: 0)
        var settingsError: Error?
        provider.setTunnelNetworkSettings(settings) { error in
            settingsError = error
            semaphore.signal()
        }
        semaphore.wait()
        if let settingsError {
            throw settingsError
        }

        if let fd = provider.packetFlow.value(forKeyPath: "socket.fileDescriptor") as? Int32 {
            ret0_.pointee = fd
            return
        }
        let fallbackFD = LibboxGetTunnelFileDescriptor()
        guard fallbackFD != -1 else {
            throw unsupported("NetworkExtension did not provide a TUN file descriptor")
        }
        ret0_.pointee = fallbackFD
    }

    func usePlatformAutoDetectControl() -> Bool { false }
    func autoDetectControl(_: Int32) throws {}
    func useProcFS() -> Bool { false }
    func underNetworkExtension() -> Bool { true }
    func includeAllNetworks() -> Bool { false }
    func clearDNSCache() {}

    // MARK: - Interface monitoring

    func startDefaultInterfaceMonitor(_ listener: (any LibboxInterfaceUpdateListenerProtocol)?) throws {
        guard let listener else { return }
        let monitor = NWPathMonitor()
        nwMonitor = monitor
        let semaphore = DispatchSemaphore(value: 0)
        monitor.pathUpdateHandler = { [weak self] path in
            self?.updateDefaultInterface(listener, path: path)
            semaphore.signal()
            monitor.pathUpdateHandler = { [weak self] path in
                self?.updateDefaultInterface(listener, path: path)
            }
        }
        monitor.start(queue: DispatchQueue(label: "app.kumo.path-monitor", qos: .utility))
        _ = semaphore.wait(timeout: .now() + 2)
    }

    private func updateDefaultInterface(
        _ listener: any LibboxInterfaceUpdateListenerProtocol,
        path: Network.NWPath
    ) {
        let pathDescription = describe(path)
        listener.updateNetworkPath(pathDescription)
        if pathDescription == lastNetworkPath {
            return
        }
        lastNetworkPath = pathDescription
        guard path.status != .unsatisfied, let interface = path.availableInterfaces.first else {
            listener.updateDefaultInterface("", interfaceIndex: -1, isExpensive: false, isConstrained: false)
            return
        }
        listener.updateDefaultInterface(
            interface.name,
            interfaceIndex: Int32(interface.index),
            isExpensive: path.isExpensive,
            isConstrained: path.isConstrained
        )
    }

    private func describe(_ path: Network.NWPath) -> String {
        var components: [String] = []
        switch path.status {
        case .satisfied: components.append("satisfied")
        case .unsatisfied: components.append("unsatisfied(\(path.unsatisfiedReason))")
        case .requiresConnection: components.append("requiresConnection")
        @unknown default: components.append("unknown")
        }
        if !path.availableInterfaces.isEmpty {
            components.append(
                "interfaces=" + path.availableInterfaces.map { "\($0.name)#\($0.index)/\($0.type)" }.joined(separator: ",")
            )
        }
        if path.supportsIPv4 { components.append("ipv4") }
        if path.supportsIPv6 { components.append("ipv6") }
        if path.supportsDNS { components.append("dns") }
        if path.isExpensive { components.append("expensive") }
        if path.isConstrained { components.append("constrained") }
        return components.joined(separator: " ")
    }

    func closeDefaultInterfaceMonitor(_: (any LibboxInterfaceUpdateListenerProtocol)?) throws {
        nwMonitor?.cancel()
        nwMonitor = nil
        lastNetworkPath = nil
    }

    func getInterfaces() throws -> any LibboxNetworkInterfaceIteratorProtocol {
        guard let monitor = nwMonitor else {
            throw unsupported("Interface monitor is not started")
        }
        let path = monitor.currentPath
        if path.status == .unsatisfied {
            return NetworkInterfaceArray([])
        }
        var interfaces: [LibboxNetworkInterface] = []
        for item in path.availableInterfaces {
            let interface = LibboxNetworkInterface()
            interface.name = item.name
            interface.index = Int32(item.index)
            switch item.type {
            case .wifi: interface.type = LibboxInterfaceTypeWIFI
            case .cellular: interface.type = LibboxInterfaceTypeCellular
            case .wiredEthernet: interface.type = LibboxInterfaceTypeEthernet
            default: interface.type = LibboxInterfaceTypeOther
            }
            interfaces.append(interface)
        }
        return NetworkInterfaceArray(interfaces)
    }

    // MARK: - CommandServerHandler

    func connectSSHAgent(_ ret0_: UnsafeMutablePointer<Int32>?) throws {
        throw unsupported("SSH agent forwarding is not supported")
    }

    func getSystemProxyStatus() throws -> LibboxSystemProxyStatus {
        let status = LibboxSystemProxyStatus()
        status.available = false
        status.enabled = false
        return status
    }

    func serviceReload() throws {}
    func serviceStop() throws {}
    func setSystemProxyEnabled(_ enabled: Bool) throws {}
    func triggerNativeCrash() throws {}

    func writeDebugMessage(_ message: String?) {
        guard let message else { return }
        Self.logger.debug("\(message, privacy: .public)")
    }

    // MARK: - Unsupported platform features

    func findConnectionOwner(
        _ ipProtocol: Int32,
        sourceAddress: String?,
        sourcePort: Int32,
        destinationAddress: String?,
        destinationPort: Int32
    ) throws -> LibboxConnectionOwner {
        throw unsupported("Connection owner lookup is not supported on iPadOS")
    }

    func readWIFIState() -> LibboxWIFIState? { nil }
    func localDNSTransport() -> (any LibboxLocalDNSTransportProtocol)? { nil }
    func usePlatformShell() -> Bool { false }

    func checkPlatformShell() throws {
        throw unsupported("Platform shell is not supported")
    }

    func openShellSession(
        _ user: LibboxPlatformUser?,
        command: String?,
        environ: (any LibboxStringIteratorProtocol)?,
        term: String?,
        rows: Int32,
        cols: Int32
    ) throws -> any LibboxShellSessionProtocol {
        throw unsupported("Shell sessions are not supported")
    }

    func lookupUser(_ username: String?) throws -> LibboxPlatformUser {
        throw unsupported("User lookup is not supported")
    }

    func readSystemSSHHostKey(_ error: NSErrorPointer) -> String { "" }
    func lookupSFTPServer(_ error: NSErrorPointer) -> String { "" }
    func tailscaleHostname() -> String { "" }
    func usePlatformBridge() -> Bool { false }

    func createBridge(_ options: LibboxBridgeOptions?) throws -> any LibboxBridgeSessionProtocol {
        throw unsupported("Platform bridge is not supported")
    }

    func startNeighborMonitor(_ listener: (any LibboxNeighborUpdateListenerProtocol)?) throws {
        throw unsupported("Neighbor monitor is not supported")
    }

    func closeNeighborMonitor(_: (any LibboxNeighborUpdateListenerProtocol)?) throws {}
    func registerMyInterface(_ name: String?) {}

    func send(_ notification: LibboxNotification?) throws {}
    func cancelNotification(_ identifier: String?, typeID: Int32) throws {}

    private func unsupported(_ message: String) -> NSError {
        NSError(
            domain: "app.kumo.relay.PacketTunnel",
            code: 2,
            userInfo: [NSLocalizedDescriptionKey: message]
        )
    }
}

/// Small array-backed iterator returned to libbox for the interface list.
private final class NetworkInterfaceArray: NSObject, LibboxNetworkInterfaceIteratorProtocol {
    private var iterator: IndexingIterator<[LibboxNetworkInterface]>
    private var nextValue: LibboxNetworkInterface?

    init(_ array: [LibboxNetworkInterface]) {
        iterator = array.makeIterator()
    }

    func hasNext() -> Bool {
        nextValue = iterator.next()
        return nextValue != nil
    }

    func next() -> LibboxNetworkInterface? {
        nextValue
    }
}
