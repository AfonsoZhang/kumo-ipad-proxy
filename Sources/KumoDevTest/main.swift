import Foundation
import KumoKit

// A dependency-free local check runner. The XCTest suite lives in Tests/ and runs in Xcode;
// this executable lets the command-line toolchain exercise the same core paths without Xcode.

final class Checks {
    var failures: [String] = []
    var passes = 0

    func check(_ condition: Bool, _ message: String, line: Int = #line) {
        if condition {
            passes += 1
        } else {
            failures.append("line \(line): \(message)")
        }
    }

    func equal<T: Equatable>(_ lhs: T, _ rhs: T, _ message: String, line: Int = #line) {
        check(lhs == rhs, "\(message) — got \(lhs), expected \(rhs)", line: line)
    }

    func throwsError(_ message: String, line: Int = #line, _ block: () throws -> Void) {
        do {
            try block()
            check(false, "\(message) — expected an error", line: line)
        } catch {
            passes += 1
        }
    }
}

struct DevFailure: Error, CustomStringConvertible {
    var description: String
}

let checks = Checks()

func sample(_ proto: ProxyProtocol) -> ProxyProfile {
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

func object(from profile: ProxyProfile, settings: AppSettings = AppSettings()) throws -> [String: Any] {
    let config = try SingBoxConfigBuilder.makeConfiguration(profile: profile, settings: settings)
    guard let object = config as? [String: Any] else { throw DevFailure(description: "not a dictionary") }
    return object
}

// MARK: - Config builder

for proto in ProxyProtocol.allCases {
    do {
        let config = try object(from: sample(proto))
        let outbounds = config["outbounds"] as? [[String: Any]] ?? []
        checks.equal(outbounds.first?["tag"] as? String, "proxy", "proxy outbound tag for \(proto)")
        let inbounds = config["inbounds"] as? [[String: Any]] ?? []
        checks.equal(inbounds.first?["type"] as? String, "tun", "tun inbound for \(proto)")
        let route = config["route"] as? [String: Any] ?? [:]
        checks.equal(route["final"] as? String, "proxy", "route final for \(proto)")
        checks.equal(route["default_domain_resolver"] as? String, "dns-direct", "domain resolver for \(proto)")
        let serialized = try JSONSerialization.data(withJSONObject: config, options: [.prettyPrinted, .sortedKeys])
        checks.check(serialized.count > 500, "serialized config for \(proto)")
    } catch {
        checks.check(false, "config build failed for \(proto): \(error)")
    }
}

do {
    let config = try object(from: sample(.socks5))
    let route = config["route"] as? [String: Any] ?? [:]
    let rules = route["rules"] as? [[String: Any]] ?? []
    if let direct = rules.firstIndex(where: { $0["clash_mode"] as? String == "Direct" }),
       let global = rules.firstIndex(where: { $0["clash_mode"] as? String == "Global" }),
       let builtInDirect = rules.firstIndex(where: { ($0["domain_suffix"] as? [String])?.contains("baidu.com") == true }) {
        checks.check(direct < global, "Direct rule precedes Global rule")
        checks.check(global < builtInDirect, "Global rule precedes rule-mode direct list")
    } else {
        checks.check(false, "clash mode rules exist")
    }
    checks.check(rules.contains { $0["action"] as? String == "sniff" }, "sniff rule exists")
    let dns = config["dns"] as? [String: Any] ?? [:]
    let dnsRules = dns["rules"] as? [[String: Any]] ?? []
    checks.equal(dnsRules.first?["server"] as? String, "dns-direct", "first DNS rule is direct in Direct mode")
    let tun = (config["inbounds"] as? [[String: Any]])?.first ?? [:]
    checks.check((tun["route_exclude_address"] as? [String])?.contains("192.168.0.0/16") == true, "private route excluded")
} catch {
    checks.check(false, "clash mode test: \(error)")
}

do {
    var settings = AppSettings()
    settings.customProxyDomains = ["  OpenAI.com ", "*.claude.ai"]
    settings.customDirectDomains = ["example.cn\nfoo.com"]
    settings.smartChinaDirect = false
    settings.blockAds = true
    let config = try object(from: sample(.socks5), settings: settings)
    let route = config["route"] as? [String: Any] ?? [:]
    let rules = route["rules"] as? [[String: Any]] ?? []
    let domains = rules.compactMap { $0["domain_suffix"] as? [String] }.flatMap { $0 }
    checks.check(domains.contains("openai.com"), "custom proxy domain normalized")
    checks.check(domains.contains("claude.ai"), "wildcard custom domain normalized")
    checks.check(domains.contains("example.cn"), "custom direct domain normalized")
    checks.check(rules.contains { $0["action"] as? String == "reject" }, "ad block rule exists")
} catch {
    checks.check(false, "domain rule test: \(error)")
}

do {
    var settings = AppSettings()
    settings.bypassLAN = false
    let config = try object(from: sample(.socks5), settings: settings)
    let rules = (config["route"] as? [String: Any])?["rules"] as? [[String: Any]] ?? []
    checks.check(!rules.contains { ($0["ip_is_private"] as? Bool) == true }, "bypassLAN=false removes private rule")
    let tun = (config["inbounds"] as? [[String: Any]])?.first ?? [:]
    checks.check(tun["route_exclude_address"] == nil, "bypassLAN=false removes excluded private routes")
} catch {
    checks.check(false, "bypassLAN test: \(error)")
}

do {
    let config = try object(from: sample(.vmess))
    let out = (config["outbounds"] as? [[String: Any]])?.first ?? [:]
    let transport = out["transport"] as? [String: Any] ?? [:]
    checks.equal(transport["type"] as? String, "ws", "VMess ws transport")
    checks.equal(transport["path"] as? String, "/ws", "VMess ws path")
    checks.equal((transport["headers"] as? [String: String])?["Host"], "cdn.example.com", "VMess ws Host header")
    let tls = out["tls"] as? [String: Any] ?? [:]
    checks.equal(tls["server_name"] as? String, "vm.example.com", "VMess SNI")
    checks.equal((tls["utls"] as? [String: Any])?["fingerprint"] as? String, "chrome", "VMess uTLS")

    let reality = try object(from: sample(.vless))
    let vless = (reality["outbounds"] as? [[String: Any]])?.first ?? [:]
    let realityTLS = vless["tls"] as? [String: Any] ?? [:]
    let realityOptions = realityTLS["reality"] as? [String: Any] ?? [:]
    checks.equal(realityOptions["enabled"] as? Bool, true, "VLESS REALITY enabled")
    checks.equal(realityOptions["public_key"] as? String, "test-public-key", "VLESS REALITY public key")
    checks.equal(vless["flow"] as? String, "xtls-rprx-vision", "VLESS flow")

    let trojan = try object(from: sample(.trojan))
    let trojanOut = (trojan["outbounds"] as? [[String: Any]])?.first ?? [:]
    checks.equal((trojanOut["transport"] as? [String: Any])?["type"] as? String, "grpc", "Trojan gRPC transport")
    checks.equal((trojanOut["transport"] as? [String: Any])?["service_name"] as? String, "grpc-svc", "Trojan service name")
} catch {
    checks.check(false, "transport/TLS test: \(error)")
}

do {
    var profile = sample(.socks5)
    profile.port = 0
    checks.throwsError("invalid port must fail") {
        _ = try SingBoxConfigBuilder.build(profile: profile, settings: AppSettings())
    }
    var bad = sample(.vless)
    bad.realityPublicKey = ""
    checks.check(bad.validationError?.contains("公钥") == true, "REALITY with empty pbk rejected")
}

// MARK: - Link parsers

do {
    let link = try ProxyLinkParser.parse("socks5://user:pass@203.0.113.5:1080#Miya%20IP")
    checks.equal(link.proto, .socks5, "socks link protocol")
    checks.equal(link.name, "Miya IP", "socks link name")
    checks.equal(link.port, 1080, "socks link port")
    checks.equal(link.username, "user", "socks link username")
    checks.equal(link.password, "pass", "socks link password")
    let quick = ProxyLinkParser.parseQuickHostLine("203.0.113.6:1081:alice:secret")
    checks.equal(quick?.proto, .socks5, "quick host line protocol")
    checks.equal(quick?.password, "secret", "quick host line password")
    checks.check(ProxyLinkParser.parseQuickHostLine("not an endpoint") == nil, "invalid quick line rejected")
}

do {
    let credentials = Data("aes-256-gcm:my-password".utf8).base64EncodedString()
    let sip = try ProxyLinkParser.parse("ss://\(credentials)@ss.example.com:8388#SS%20Node")
    checks.equal(sip.cipher, "aes-256-gcm", "SS cipher")
    checks.equal(sip.password, "my-password", "SS password")
    let legacyPayload = Data("aes-128-gcm:legacy-pass@ss2.example.com:8389".utf8).base64EncodedString()
    let legacy = try ProxyLinkParser.parse("ss://\(legacyPayload)#Legacy")
    checks.equal(legacy.host, "ss2.example.com", "legacy SS host")
    checks.equal(legacy.port, 8389, "legacy SS port")
}

do {
    let uuid = "7f0a5be6-0a3a-4e1c-9f6c-3a0f5d6a2b11"
    let object: [String: Any] = [
        "v": "2", "ps": "VMess WS", "add": "vm.example.com", "port": "443",
        "id": uuid, "aid": "0", "scy": "auto", "net": "ws", "host": "cdn.example.com",
        "path": "/ws", "tls": "tls", "sni": "vm.example.com",
    ]
    let data = try JSONSerialization.data(withJSONObject: object)
    let profile = try ProxyLinkParser.parse("vmess://" + data.base64EncodedString())
    checks.equal(profile.proto, .vmess, "VMess link protocol")
    checks.equal(profile.transport, .ws, "VMess link transport")
    checks.equal(profile.path, "/ws", "VMess link path")
    checks.equal(profile.hostHeader, "cdn.example.com", "VMess link host")
    checks.equal(profile.tls, true, "VMess link TLS")
    checks.check(profile.validationError == nil, "VMess link valid")

    let vless = try ProxyLinkParser.parse("vless://\(uuid)@edge.example.com:443?security=reality&sni=www.example.com&fp=chrome&pbk=test-public-key&sid=abcd&type=tcp&flow=xtls-rprx-vision#Reality")
    checks.equal(vless.reality, true, "VLESS link REALITY")
    checks.equal(vless.realityPublicKey, "test-public-key", "VLESS link pbk")
    checks.equal(vless.flow, "xtls-rprx-vision", "VLESS link flow")
    checks.check(vless.validationError == nil, "VLESS link valid")

    let trojan = try ProxyLinkParser.parse("trojan://secret@tr.example.com:443?security=tls&sni=tr.example.com&type=ws&path=%2Fws&host=cdn.example.com#Trojan")
    checks.equal(trojan.proto, .trojan, "Trojan link protocol")
    checks.equal(trojan.transport, .ws, "Trojan link transport")
    checks.equal(trojan.path, "/ws", "Trojan link path")
    checks.check(trojan.validationError == nil, "Trojan link valid")

    let hy2 = try ProxyLinkParser.parse("hysteria2://pass@hy.example.com:443?sni=hy.example.com&obfs=salamander&obfs-password=obfs-secret#HY2")
    checks.equal(hy2.proto, .hysteria2, "HY2 link protocol")
    checks.equal(hy2.obfs, "salamander", "HY2 link obfs")
    checks.equal(hy2.obfsPassword, "obfs-secret", "HY2 link obfs password")
    checks.check(hy2.validationError == nil, "HY2 link valid")
}

do {
    let links = "socks5://a:b@203.0.113.5:1080#A\nsocks5://a:b@203.0.113.5:1080#A-dup\n"
    let encoded = Data(links.utf8).base64EncodedString()
    let result = SubscriptionParser.parse(encoded, sourceName: "Test Sub")
    checks.equal(result.format, .base64Encoded, "base64 subscription format")
    checks.equal(result.profiles.count, 1, "base64 subscription dedupe")
    checks.equal(result.profiles.first?.source, "Test Sub", "import source name")

    let quick = SubscriptionParser.parse("203.0.113.10:1080:user:pass\n203.0.113.11:1080\n")
    checks.equal(quick.profiles.count, 2, "quick host list import")
    checks.equal(quick.profiles.first?.username, "user", "quick host list user")
}

do {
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
    checks.equal(result.format, .clashYAML, "clash format")
    checks.equal(result.profiles.count, 4, "clash proxies count (issues: \(result.issues))")
    if let tokyo = result.profiles.first(where: { $0.name == "Tokyo WS" }) {
        checks.equal(tokyo.proto, .vmess, "clash VMess proto")
        checks.equal(tokyo.transport, .ws, "clash VMess transport")
        checks.equal(tokyo.path, "/relay", "clash VMess ws path")
        checks.equal(tokyo.hostHeader, "cdn.example.com", "clash VMess Host header")
        checks.equal(tokyo.tls, true, "clash VMess tls")
        checks.equal(tokyo.sni, "jp.example.com", "clash VMess sni")
    } else { checks.check(false, "clash VMess profile missing") }
    if let inline = result.profiles.first(where: { $0.name == "Inline HTTP" }) {
        checks.equal(inline.proto, .http, "clash inline HTTP proto")
        checks.equal(inline.username, "u", "clash inline HTTP username")
    } else { checks.check(false, "clash inline profile missing") }
    if let reality = result.profiles.first(where: { $0.name == "Reality" }) {
        checks.equal(reality.reality, true, "clash VLESS REALITY")
        checks.equal(reality.realityPublicKey, "real-public-key", "clash REALITY pbk")
        checks.equal(reality.flow, "xtls-rprx-vision", "clash VLESS flow")
    } else { checks.check(false, "clash reality profile missing") }
}

// MARK: - Formatting and app model

checks.equal(["  Example.com ", "*.openai.com, .claude.ai", "bad/path", "https://ignored.com"].normalizedDomainList(),
             ["example.com", "openai.com", "claude.ai"], "domain normalization")
checks.equal(KumoFormat.bytes(1_048_576), "1.00 MB", "byte formatting")
checks.equal(KumoFormat.duration(90_061), "1天 01:01:01", "duration formatting")

let stateURL = KumoStore.temporary(name: "store-roundtrip").fileURL
do {
    let store = KumoStore(fileURL: stateURL)
    let profile = sample(.socks5)
    let state = PersistedState(profiles: [profile], selectedProfileID: profile.id, settings: AppSettings(mode: .global, onboardingComplete: true))
    try store.save(state)
    let loaded = KumoStore(fileURL: stateURL).load()
    checks.equal(loaded?.profiles.count, 1, "store roundtrip profiles")
    checks.equal(loaded?.settings.mode, .global, "store roundtrip mode")
    checks.equal(loaded?.selectedProfileID, profile.id, "store roundtrip selection")
} catch {
    checks.check(false, "store roundtrip failed: \(error)")
}

await MainActor.run {
    let model = AppModel(store: KumoStore.temporary(name: "appmodel"), controller: PreviewTunnelController())
    var newProfile = sample(.socks5)
    newProfile.name = "Miya IP"
    checks.check(model.saveProfile(newProfile), "save valid profile")
    checks.equal(model.profiles.count, 1, "saved profile count")
    checks.equal(model.selectedProfileID, newProfile.id, "new profile selected")

    let duplicate = model.addProfiles([newProfile])
    checks.equal(duplicate, 0, "duplicate import skipped")
    var another = sample(.http)
    another.host = "203.0.113.99"
    checks.equal(model.addProfiles([another, another]), 1, "dedupe within import batch")
    checks.equal(model.profiles.count, 2, "profile count after import")

    var invalid = sample(.vless)
    invalid.uuid = "not-a-uuid"
    checks.check(!model.saveProfile(invalid), "invalid profile rejected")
    checks.check(model.errorMessage != nil, "invalid profile surfaces message")

    model.setMode(.global)
    checks.equal(model.settings.mode, .global, "setMode updates settings")
    checks.check(model.updateDomainList(.proxy, text: "OpenAI.com\n*.claude.ai"), "domain list changed")
    checks.equal(model.settings.customProxyDomains, ["openai.com", "claude.ai"], "domain list normalized in model")
    checks.check(!model.updateDomainList(.proxy, text: "openai.com claude.ai"), "same domain list reports unchanged")

    model.deleteProfile(newProfile.id)
    checks.equal(model.profiles.count, 1, "profile deleted")
    checks.equal(model.selectedProfileID, another.id, "selection moves to remaining profile")

    model.route = .nodes
    model.openMiyaProfile()
    if case let .addProfile(template) = model.modal {
        checks.equal(template.name, "Miya IP", "Miya template name")
        checks.equal(template.proto, .socks5, "Miya template protocol")
    } else {
        checks.check(false, "Miya template modal opens")
    }
}

// Export fixtures for the external Libbox parser check when a directory is supplied.
if let dash = CommandLine.arguments.firstIndex(of: "--export-configs") {
    let output = CommandLine.arguments.count > dash + 1
        ? CommandLine.arguments[dash + 1]
        : "/tmp/kumo-config-check"
    do {
        try? FileManager.default.removeItem(atPath: output)
        try FileManager.default.createDirectory(atPath: output, withIntermediateDirectories: true)
        var settings = AppSettings()
        settings.customDirectDomains = ["example.cn"]
        settings.customProxyDomains = ["openai.com"]
        for proto in ProxyProtocol.allCases {
            let json = try SingBoxConfigBuilder.build(profile: sample(proto), settings: settings)
            try json.write(toFile: "\(output)/\(proto.rawValue).json", atomically: true, encoding: .utf8)
        }
        print("Wrote \(ProxyProtocol.allCases.count) config fixtures to \(output)")
    } catch {
        checks.check(false, "export configs failed: \(error)")
    }
}

if checks.failures.isEmpty {
    print("PASS: \(checks.passes) checks")
    exit(0)
} else {
    print("FAIL: \(checks.failures.count) failures, \(checks.passes) passes")
    for failure in checks.failures { print("  - \(failure)") }
    exit(1)
}
