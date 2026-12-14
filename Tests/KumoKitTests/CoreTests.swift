import XCTest
@testable import KumoKit

final class ConfigBuilderTests: XCTestCase {
    func testCompilesAllSupportedProtocols() throws {
        for proto in ProxyProtocol.allCases {
            let settings = AppSettings()
            let json = try SingBoxConfigBuilder.build(profile: sample(proto), settings: settings)
            let object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
            let outbounds = try XCTUnwrap(object["outbounds"] as? [[String: Any]])
            XCTAssertEqual(outbounds.first?["tag"] as? String, "proxy", "\(proto)")
            let inbounds = try XCTUnwrap(object["inbounds"] as? [[String: Any]])
            XCTAssertEqual(inbounds.first?["type"] as? String, "tun")
            let route = try XCTUnwrap(object["route"] as? [String: Any])
            XCTAssertEqual(route["final"] as? String, "proxy")
            XCTAssertEqual(route["default_domain_resolver"] as? String, "dns-direct")
        }
    }

    func testModeRulesPrecedeRuleModeRules() throws {
        let config = try SingBoxConfigBuilder.makeConfiguration(profile: sample(.socks5), settings: AppSettings())
        let route = try XCTUnwrap(config["route"] as? [String: Any])
        let rules = try XCTUnwrap(route["rules"] as? [[String: Any]])
        let globalIndex = try XCTUnwrap(rules.firstIndex { $0["clash_mode"] as? String == "Global" })
        let builtInDirectIndex = try XCTUnwrap(rules.firstIndex { ($0["domain_suffix"] as? [String])?.contains("baidu.com") == true })
        XCTAssertLessThan(globalIndex, builtInDirectIndex)
        XCTAssertEqual(rules[globalIndex]["outbound"] as? String, "proxy")
        let directIndex = try XCTUnwrap(rules.firstIndex { $0["clash_mode"] as? String == "Direct" })
        XCTAssertLessThan(directIndex, globalIndex)
    }

    func testDirectModeIsFirstMatch() throws {
        let config = try SingBoxConfigBuilder.makeConfiguration(profile: sample(.socks5), settings: AppSettings())
        let route = try XCTUnwrap(config["route"] as? [String: Any])
        let rules = try XCTUnwrap(route["rules"] as? [[String: Any]])
        let direct = rules.first { $0["clash_mode"] as? String == "Direct" }
        XCTAssertEqual(direct?["outbound"] as? String, "direct")
        let global = rules.first { $0["clash_mode"] as? String == "Global" }
        XCTAssertEqual(global?["outbound"] as? String, "proxy")
    }

    func testCustomDomainsAndAdBlockAreNormalized() throws {
        var settings = AppSettings()
        settings.customProxyDomains = ["  OpenAI.com ", "*.claude.ai"]
        settings.customDirectDomains = ["example.cn\nfoo.com"]
        settings.smartChinaDirect = false
        settings.blockAds = true
        let config = try SingBoxConfigBuilder.makeConfiguration(profile: sample(.socks5), settings: settings)
        let route = try XCTUnwrap(config["route"] as? [String: Any])
        let rules = try XCTUnwrap(route["rules"] as? [[String: Any]])
        let proxyDomains = rules.compactMap { $0["domain_suffix"] as? [String] }.flatMap { $0 }
        XCTAssertTrue(proxyDomains.contains("openai.com"))
        XCTAssertTrue(proxyDomains.contains("claude.ai"))
        XCTAssertTrue(proxyDomains.contains("example.cn"))
        XCTAssertTrue(rules.contains { $0["action"] as? String == "reject" })
        XCTAssertFalse(rules.contains { $0["domain_suffix"] as? [String] == SingBoxConfigBuilder.builtInDirectSuffixes })
    }

    func testBypassLANControlsPrivateRules() throws {
        var settings = AppSettings()
        settings.bypassLAN = false
        let config = try SingBoxConfigBuilder.makeConfiguration(profile: sample(.socks5), settings: settings)
        let route = try XCTUnwrap(config["route"] as? [String: Any])
        let rules = try XCTUnwrap(route["rules"] as? [[String: Any]])
        XCTAssertFalse(rules.contains { ($0["ip_is_private"] as? Bool) == true })
        let tun = try XCTUnwrap((config["inbounds"] as? [[String: Any]])?.first)
        XCTAssertNil(tun["route_exclude_address"])
    }

    func testTLSAndTransportFields() throws {
        let vmess = try SingBoxConfigBuilder.makeConfiguration(profile: sample(.vmess), settings: AppSettings())
        let vmessOutbound = try XCTUnwrap((vmess["outbounds"] as? [[String: Any]])?.first)
        let vmessTransport = try XCTUnwrap(vmessOutbound["transport"] as? [String: Any])
        XCTAssertEqual(vmessTransport["type"] as? String, "ws")
        XCTAssertEqual(vmessTransport["path"] as? String, "/ws")
        let headers = try XCTUnwrap(vmessTransport["headers"] as? [String: String])
        XCTAssertEqual(headers["Host"], "cdn.example.com")
        let tls = try XCTUnwrap(vmessOutbound["tls"] as? [String: Any])
        XCTAssertEqual(tls["server_name"] as? String, "vm.example.com")
        XCTAssertEqual((tls["utls"] as? [String: Any])?["fingerprint"] as? String, "chrome")

        let reality = try SingBoxConfigBuilder.makeConfiguration(profile: sample(.vless), settings: AppSettings())
        let vlessOutbound = try XCTUnwrap((reality["outbounds"] as? [[String: Any]])?.first)
        let realityTLS = try XCTUnwrap(vlessOutbound["tls"] as? [String: Any])
        XCTAssertEqual((realityTLS["reality"] as? [String: Any])?["enabled"] as? Bool, true)
        XCTAssertEqual((realityTLS["reality"] as? [String: Any])?["public_key"] as? String, "test-public-key")

        let trojan = try SingBoxConfigBuilder.makeConfiguration(profile: sample(.trojan), settings: AppSettings())
        let trojanOutbound = try XCTUnwrap((trojan["outbounds"] as? [[String: Any]])?.first)
        XCTAssertEqual((trojanOutbound["transport"] as? [String: Any])?["type"] as? String, "grpc")
    }

    func testDisabledProfileFailsWithLocalizedMessage() {
        var profile = sample(.socks5)
        profile.port = 0
        XCTAssertThrowsError(try SingBoxConfigBuilder.build(profile: profile, settings: AppSettings())) { error in
            XCTAssertTrue(error.localizedDescription.contains("端口"))
        }
    }

    /// Exports configs for the external Libbox 1.14.3 parser check (scripts/validate_configs.sh).
    func testExportConfigFixturesForLibboxValidation() throws {
        let output = ProcessInfo.processInfo.environment["KUMO_CONFIG_EXPORT"]
            ?? "/tmp/kumo-config-check"
        try? FileManager.default.removeItem(atPath: output)
        try FileManager.default.createDirectory(atPath: output, withIntermediateDirectories: true)
        var settings = AppSettings()
        settings.customDirectDomains = ["example.cn"]
        settings.customProxyDomains = ["openai.com"]
        for proto in ProxyProtocol.allCases {
            let json = try SingBoxConfigBuilder.build(profile: sample(proto), settings: settings)
            try json.write(
                toFile: "\(output)/\(proto.rawValue).json",
                atomically: true,
                encoding: .utf8
            )
        }
    }

    private func sample(_ proto: ProxyProtocol) -> ProxyProfile {
        let uuid = "7f0a5be6-0a3a-4e1c-9f6c-3a0f5d6a2b11"
        switch proto {
        case .socks5:
            return ProxyProfile(name: "Miya", proto: .socks5, host: "203.0.113.24", port: 1080,
                                username: "user", password: "pass", cipher: "")
        case .http:
            return ProxyProfile(name: "HTTP", proto: .http, host: "203.0.113.25", port: 8443,
                                username: "user", password: "pass", cipher: "",
                                tls: true, sni: "proxy.example.com", fingerprint: "")
        case .shadowsocks:
            return ProxyProfile(name: "SS", proto: .shadowsocks, host: "203.0.113.26", port: 8388,
                                password: "secret", cipher: "aes-256-gcm")
        case .vmess:
            return ProxyProfile(name: "VMess", proto: .vmess, host: "vm.example.com", port: 443,
                                uuid: uuid, cipher: "auto", transport: .ws, path: "/ws",
                                hostHeader: "cdn.example.com", tls: true, sni: "vm.example.com")
        case .vless:
            return ProxyProfile(name: "VLESS", proto: .vless, host: "edge.example.com", port: 443,
                                uuid: uuid, flow: "xtls-rprx-vision", cipher: "auto",
                                tls: true, sni: "www.example.com", fingerprint: "chrome",
                                reality: true, realityPublicKey: "test-public-key", realityShortID: "abcd")
        case .trojan:
            return ProxyProfile(name: "Trojan", proto: .trojan, host: "tr.example.com", port: 443,
                                password: "secret", cipher: "auto", transport: .grpc,
                                serviceName: "grpc-svc", tls: true, sni: "tr.example.com")
        case .hysteria2:
            return ProxyProfile(name: "HY2", proto: .hysteria2, host: "hy.example.com", port: 443,
                                password: "secret", cipher: "auto", tls: true,
                                sni: "hy.example.com", obfs: "salamander", obfsPassword: "obfs-secret")
        }
    }
}

final class LinkAndSubscriptionTests: XCTestCase {
    func testSOCKSAndHostPortFormats() throws {
        let link = try ProxyLinkParser.parse("socks5://user:pass@203.0.113.5:1080#Miya%20IP")
        XCTAssertEqual(link.proto, .socks5)
        XCTAssertEqual(link.name, "Miya IP")
        XCTAssertEqual(link.host, "203.0.113.5")
        XCTAssertEqual(link.port, 1080)
        XCTAssertEqual(link.username, "user")
        XCTAssertEqual(link.password, "pass")
        let quick = try XCTUnwrap(ProxyLinkParser.parseQuickHostLine("203.0.113.6:1081:alice:secret"))
        XCTAssertEqual(quick.proto, .socks5)
        XCTAssertEqual(quick.username, "alice")
        XCTAssertEqual(quick.password, "secret")
        XCTAssertNil(ProxyLinkParser.parseQuickHostLine("not an endpoint"))
    }

    func testShadowsocksSIP002AndLegacy() throws {
        let credentials = Data("aes-256-gcm:my-password".utf8).base64EncodedString()
        let sip = try ProxyLinkParser.parse("ss://\(credentials)@ss.example.com:8388#SS%20Node")
        XCTAssertEqual(sip.proto, .shadowsocks)
        XCTAssertEqual(sip.cipher, "aes-256-gcm")
        XCTAssertEqual(sip.password, "my-password")
        XCTAssertEqual(sip.name, "SS Node")
        let legacyPayload = Data("aes-128-gcm:legacy-pass@ss2.example.com:8389".utf8).base64EncodedString()
        let legacy = try ProxyLinkParser.parse("ss://\(legacyPayload)#Legacy")
        XCTAssertEqual(legacy.cipher, "aes-128-gcm")
        XCTAssertEqual(legacy.host, "ss2.example.com")
        XCTAssertEqual(legacy.port, 8389)
    }

    func testVMessShareLink() throws {
        let uuid = "7f0a5be6-0a3a-4e1c-9f6c-3a0f5d6a2b11"
        let object: [String: Any] = [
            "v": "2", "ps": "VMess WS", "add": "vm.example.com", "port": "443",
            "id": uuid, "aid": "0", "scy": "auto", "net": "ws", "host": "cdn.example.com",
            "path": "/ws", "tls": "tls", "sni": "vm.example.com",
        ]
        let data = try JSONSerialization.data(withJSONObject: object)
        let link = "vmess://" + data.base64EncodedString()
        let profile = try ProxyLinkParser.parse(link)
        XCTAssertEqual(profile.proto, .vmess)
        XCTAssertEqual(profile.name, "VMess WS")
        XCTAssertEqual(profile.transport, .ws)
        XCTAssertEqual(profile.path, "/ws")
        XCTAssertEqual(profile.hostHeader, "cdn.example.com")
        XCTAssertTrue(profile.tls)
        XCTAssertEqual(profile.sni, "vm.example.com")
        XCTAssertNil(profile.validationError)
    }

    func testVLESSRealityTrojanAndHysteria2Links() throws {
        let uuid = "7f0a5be6-0a3a-4e1c-9f6c-3a0f5d6a2b11"
        let vless = try ProxyLinkParser.parse("vless://\(uuid)@edge.example.com:443?security=reality&sni=www.example.com&fp=chrome&pbk=test-public-key&sid=abcd&type=tcp&flow=xtls-rprx-vision#Reality")
        XCTAssertEqual(vless.proto, .vless)
        XCTAssertTrue(vless.reality)
        XCTAssertEqual(vless.realityPublicKey, "test-public-key")
        XCTAssertEqual(vless.flow, "xtls-rprx-vision")
        XCTAssertNil(vless.validationError)

        let trojan = try ProxyLinkParser.parse("trojan://secret@tr.example.com:443?security=tls&sni=tr.example.com&type=ws&path=%2Fws&host=cdn.example.com#Trojan")
        XCTAssertEqual(trojan.proto, .trojan)
        XCTAssertEqual(trojan.transport, .ws)
        XCTAssertEqual(trojan.path, "/ws")
        XCTAssertEqual(trojan.password, "secret")
        XCTAssertNil(trojan.validationError)

        let hy2 = try ProxyLinkParser.parse("hysteria2://pass@hy.example.com:443?sni=hy.example.com&obfs=salamander&obfs-password=obfs-secret#HY2")
        XCTAssertEqual(hy2.proto, .hysteria2)
        XCTAssertEqual(hy2.obfs, "salamander")
        XCTAssertEqual(hy2.obfsPassword, "obfs-secret")
        XCTAssertNil(hy2.validationError)
    }

    func testBase64SubscriptionAndDedupe() {
        let links = "socks5://a:b@203.0.113.5:1080#A\nsocks5://a:b@203.0.113.5:1080#A-dup\n"
        let encoded = Data(links.utf8).base64EncodedString()
        let result = SubscriptionParser.parse(encoded, sourceName: "Test Sub")
        XCTAssertEqual(result.format, .base64Encoded)
        XCTAssertEqual(result.profiles.count, 1)
        XCTAssertEqual(result.profiles.first?.source, "Test Sub")
    }

    func testClashYAMLProxies() throws {
        let yaml = """
        mixed-port: 7890
        proxies:
          - name: "🇭🇰 Hong Kong"
            type: ss
            server: hk.example.com
            port: 8388
            cipher: aes-256-gcm
            password: "secret"
          - name: Tokyo WS
            type: vmess
            server: jp.example.com
            port: 443
            uuid: 7f0a5be6-0a3a-4e1c-9f6c-3a0f5d6a2b11
            alterId: 0
            cipher: auto
            tls: true
            servername: jp.example.com
            network: ws
            ws-opts:
              path: /relay
              headers:
                Host: cdn.example.com
          - {name: Inline HTTP, type: http, server: 203.0.113.8, port: 8080, username: u, password: p}
          - name: Reality
            type: vless
            server: sg.example.com
            port: 443
            uuid: 7f0a5be6-0a3a-4e1c-9f6c-3a0f5d6a2b11
            tls: true
            servername: www.example.com
            flow: xtls-rprx-vision
            client-fingerprint: chrome
            reality-opts:
              public-key: real-public-key
              short-id: abcd
        proxy-groups:
          - name: PROXY
            type: select
            proxies: [Hong Kong]
        """
        let result = SubscriptionParser.parse(yaml, sourceName: "ClashSub")
        XCTAssertEqual(result.format, .clashYAML)
        XCTAssertEqual(result.profiles.count, 4, "issues: \(result.issues)")
        let tokyo = try XCTUnwrap(result.profiles.first { $0.name == "Tokyo WS" })
        XCTAssertEqual(tokyo.proto, .vmess)
        XCTAssertEqual(tokyo.transport, .ws)
        XCTAssertEqual(tokyo.path, "/relay")
        XCTAssertEqual(tokyo.hostHeader, "cdn.example.com")
        XCTAssertTrue(tokyo.tls)
        XCTAssertEqual(tokyo.sni, "jp.example.com")
        let inline = try XCTUnwrap(result.profiles.first { $0.name == "Inline HTTP" })
        XCTAssertEqual(inline.proto, .http)
        XCTAssertEqual(inline.username, "u")
        let reality = try XCTUnwrap(result.profiles.first { $0.name == "Reality" })
        XCTAssertTrue(reality.reality)
        XCTAssertEqual(reality.realityPublicKey, "real-public-key")
        XCTAssertTrue(reality.flow == "xtls-rprx-vision")
    }
}

final class FormattingTests: XCTestCase {
    func testDomainListNormalization() {
        let list = ["  Example.com ", "*.openai.com, .claude.ai", "bad/path", "https://ignored.com"]
        XCTAssertEqual(list.normalizedDomainList(), ["example.com", "openai.com", "claude.ai"])
    }

    func testByteAndDurationFormatting() {
        XCTAssertEqual(KumoFormat.bytes(0), "0 B")
        XCTAssertEqual(KumoFormat.bytes(1_048_576), "1.00 MB")
        XCTAssertEqual(KumoFormat.duration(65), "00:01:05")
        XCTAssertEqual(KumoFormat.duration(90_061), "1天 01:01:01")
    }
}
