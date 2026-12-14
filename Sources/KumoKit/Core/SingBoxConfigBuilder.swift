import Foundation

/// Compiles one `ProxyProfile` + `AppSettings` into a complete sing-box 1.14 configuration.
public struct SingBoxConfigBuilder {
    public static let engineVersion = "1.14.3"

    /// A curated, bundled list used by Rule mode. It is intentionally not a remote geosite download:
    /// the first connection never has to wait for GitHub and works before a proxy is usable.
    public static let builtInDirectSuffixes: [String] = [
        "cn", "baidu.com", "bdstatic.com", "qq.com", "qpic.cn", "qlogo.cn", "gtimg.cn",
        "wechat.com", "weixin.qq.com", "tencent.com", "taobao.com", "tmall.com", "alicdn.com",
        "aliyun.com", "alipay.com", "alibaba.com", "jd.com", "360buyimg.com", "bilibili.com",
        "hdslb.com", "douyin.com", "douyinpic.com", "douyinvod.com", "byteimg.com",
        "bytedance.com", "toutiao.com", "ixigua.com", "weibo.com", "weibo.cn", "sina.com.cn",
        "sinaimg.cn", "163.com", "126.net", "netease.com", "music.126.net", "mi.com",
        "xiaomi.com", "miui.com", "huawei.com", "hicloud.com", "meituan.com", "dianping.com",
        "pinduoduo.com", "yangkeduo.com", "zhihu.com", "zhimg.com", "kuaishou.com", "gifshow.com",
        "sohu.com", "ifeng.com", "ctrip.com", "qunar.com", "12306.cn", "amap.com", "autonavi.com",
        "didiglobal.com", "xiaojukeji.com", "csdn.net", "cnblogs.com", "oschina.net", "gitee.com",
        "douban.com", "doubanio.com", "ele.me", "smzdm.com", "cctv.com", "people.com.cn",
        "xinhuanet.com",
    ]

    /// Common advertising / analytics endpoints rejected in Rule mode.
    public static let adBlockSuffixes: [String] = [
        "doubleclick.net", "googlesyndication.com", "googleadservices.com", "google-analytics.com",
        "googletagmanager.com", "adsrvr.org", "taboola.com", "outbrain.com", "criteo.com",
        "adnxs.com", "amazon-adsystem.com", "app-measurement.com", "appsflyer.com", "adjust.com",
        "pangle.io", "pangolin-sdk-toutiao.com",
    ]

    public static let allowedShadowsocksMethods: Set<String> = [
        "none", "aes-128-gcm", "aes-192-gcm", "aes-256-gcm", "chacha20-ietf-poly1305",
        "xchacha20-ietf-poly1305", "2022-blake3-aes-128-gcm", "2022-blake3-aes-256-gcm",
        "2022-blake3-chacha20-poly1305", "aes-128-ctr", "aes-192-ctr", "aes-256-ctr",
        "aes-128-cfb", "aes-192-cfb", "aes-256-cfb", "rc4-md5", "chacha20-ietf", "xchacha20",
    ]

    public static let allowedVMessSecurities: Set<String> = [
        "auto", "none", "zero", "aes-128-gcm", "chacha20-poly1305", "aes-128-cfb",
    ]

    public static let allowedFingerprints: Set<String> = [
        "chrome", "firefox", "edge", "safari", "ios", "android", "random", "randomized", "360", "qq",
        "chrome_psk", "chrome_psk_shuffle", "chrome_padding_psk_shuffle", "chrome_pq", "chrome_pq_psk",
    ]

    public static let privateRoutes: [String] = [
        "10.0.0.0/8", "100.64.0.0/10", "169.254.0.0/16", "172.16.0.0/12",
        "192.168.0.0/16", "224.0.0.0/4", "255.255.255.255/32",
        "fc00::/7", "fe80::/10", "ff00::/8",
    ]

    public static func build(profile rawProfile: ProxyProfile, settings: AppSettings) throws -> String {
        let configuration = try makeConfiguration(profile: rawProfile, settings: settings)
        let data = try JSONSerialization.data(
            withJSONObject: configuration,
            options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        )
        guard let string = String(data: data, encoding: .utf8) else {
            throw KumoError.invalidConfiguration("JSON 编码失败")
        }
        return string + "\n"
    }

    public static func makeConfiguration(profile rawProfile: ProxyProfile, settings: AppSettings) throws -> [String: Any] {
        var profile = rawProfile
        profile.normalize()
        if let error = profile.validationError {
            throw KumoError.invalidProfile(error)
        }
        let outbound = try makeOutbound(profile)
        let customDirect = settings.customDirectDomains.normalizedDomainList()
        let customProxy = settings.customProxyDomains.normalizedDomainList()

        var configuration: [String: Any] = [:]
        configuration["log"] = [
            "level": "info",
            "timestamp": true,
        ]

        // DNS is resolved by the proxy only when Rule/Global says so. `dns-direct` is also the
        // resolver for domain-named proxy servers, avoiding a bootstrapping loop.
        let directDNS = settings.directDNS.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "223.5.5.5" : settings.directDNS.trimmingCharacters(in: .whitespacesAndNewlines)
        let remoteDNS = settings.remoteDNS.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "1.1.1.1" : settings.remoteDNS.trimmingCharacters(in: .whitespacesAndNewlines)
        var dnsRules: [[String: Any]] = [
            ["clash_mode": ProxyMode.direct.rawValue, "action": "route", "server": "dns-direct"],
            ["clash_mode": ProxyMode.global.rawValue, "action": "route", "server": "dns-proxy"],
        ]
        if !customProxy.isEmpty {
            dnsRules.append(["domain_suffix": customProxy, "action": "route", "server": "dns-proxy"])
        }
        if settings.smartChinaDirect {
            dnsRules.append(["domain_suffix": builtInDirectSuffixes, "action": "route", "server": "dns-direct"])
        }
        if !customDirect.isEmpty {
            dnsRules.append(["domain_suffix": customDirect, "action": "route", "server": "dns-direct"])
        }
        configuration["dns"] = [
            "servers": [
                ["type": "udp", "tag": "dns-direct", "server": directDNS, "detour": "direct"],
                ["type": "tcp", "tag": "dns-proxy", "server": remoteDNS, "detour": "proxy"],
            ],
            "rules": dnsRules,
            "final": "dns-proxy",
            "strategy": "prefer_ipv4",
            "independent_cache": true,
        ]

        var tun: [String: Any] = [
            "type": "tun",
            "tag": "tun-in",
            "address": ["172.19.0.1/30", "fdfe:dcba:9876::1/126"],
            "mtu": 9000,
            "auto_route": true,
            "strict_route": true,
            "stack": "system",
        ]
        if settings.bypassLAN {
            tun["route_exclude_address"] = privateRoutes
        }
        configuration["inbounds"] = [tun]

        configuration["outbounds"] = [
            outbound,
            ["type": "direct", "tag": "direct"],
        ]

        var routeRules: [[String: Any]] = [
            ["action": "sniff"],
            ["protocol": "dns", "action": "hijack-dns"],
            ["clash_mode": ProxyMode.direct.rawValue, "outbound": "direct"],
            ["clash_mode": ProxyMode.global.rawValue, "outbound": "proxy"],
        ]
        if settings.bypassLAN {
            routeRules.append(["ip_is_private": true, "outbound": "direct"])
        }
        if !customProxy.isEmpty {
            routeRules.append(["domain_suffix": customProxy, "outbound": "proxy"])
        }
        if settings.blockAds {
            routeRules.append(["domain_suffix": adBlockSuffixes, "action": "reject"])
        }
        if settings.smartChinaDirect {
            routeRules.append(["domain_suffix": builtInDirectSuffixes, "outbound": "direct"])
        }
        if !customDirect.isEmpty {
            routeRules.append(["domain_suffix": customDirect, "outbound": "direct"])
        }

        configuration["route"] = [
            "auto_detect_interface": true,
            "default_domain_resolver": "dns-direct",
            "final": "proxy",
            "rules": routeRules,
        ]

        configuration["experimental"] = [
            "clash_api": [
                "external_controller": "127.0.0.1:9090",
                "default_mode": settings.mode.rawValue,
            ],
        ]
        return configuration
    }

    // MARK: - Outbound compilation

    private static func makeOutbound(_ profile: ProxyProfile) throws -> [String: Any] {
        var outbound: [String: Any] = [:]
        let base = profile.host
        let host = base.trimmingCharacters(in: .whitespacesAndNewlines)
        let port = profile.port

        switch profile.proto {
        case .socks5:
            outbound = [
                "type": "socks",
                "tag": "proxy",
                "server": host,
                "server_port": port,
                "version": "5",
            ]
            if !profile.username.isEmpty { outbound["username"] = profile.username }
            if !profile.password.isEmpty { outbound["password"] = profile.password }

        case .http:
            outbound = [
                "type": "http",
                "tag": "proxy",
                "server": host,
                "server_port": port,
            ]
            if !profile.username.isEmpty { outbound["username"] = profile.username }
            if !profile.password.isEmpty { outbound["password"] = profile.password }
            if profile.tls {
                outbound["tls"] = tlsOptions(profile, includeUTLS: false)
            }

        case .shadowsocks:
            let method = profile.cipher.lowercased()
            guard allowedShadowsocksMethods.contains(method) else {
                throw KumoError.invalidConfiguration("不支持的 Shadowsocks 加密方式：\(profile.cipher)")
            }
            outbound = [
                "type": "shadowsocks",
                "tag": "proxy",
                "server": host,
                "server_port": port,
                "method": method,
                "password": profile.password,
            ]

        case .vmess:
            let security = profile.cipher.isEmpty ? "auto" : profile.cipher.lowercased()
            guard allowedVMessSecurities.contains(security) else {
                throw KumoError.invalidConfiguration("不支持的 VMess 加密方式：\(profile.cipher)")
            }
            outbound = [
                "type": "vmess",
                "tag": "proxy",
                "server": host,
                "server_port": port,
                "uuid": profile.uuid,
                "security": security,
                "alter_id": profile.alterID,
            ]
            addTransport(profile, to: &outbound)
            if profile.effectiveTLS {
                outbound["tls"] = tlsOptions(profile, includeUTLS: true)
            }

        case .vless:
            outbound = [
                "type": "vless",
                "tag": "proxy",
                "server": host,
                "server_port": port,
                "uuid": profile.uuid,
            ]
            if !profile.flow.isEmpty { outbound["flow"] = profile.flow }
            addTransport(profile, to: &outbound)
            if profile.effectiveTLS {
                outbound["tls"] = tlsOptions(profile, includeUTLS: true)
            }

        case .trojan:
            outbound = [
                "type": "trojan",
                "tag": "proxy",
                "server": host,
                "server_port": port,
                "password": profile.password,
            ]
            addTransport(profile, to: &outbound)
            if profile.effectiveTLS {
                outbound["tls"] = tlsOptions(profile, includeUTLS: true)
            }

        case .hysteria2:
            outbound = [
                "type": "hysteria2",
                "tag": "proxy",
                "server": host,
                "server_port": port,
                "password": profile.password,
            ]
            if !profile.obfs.isEmpty {
                let obfsType = profile.obfs.lowercased()
                guard obfsType == "salamander" || obfsType == "gecko" else {
                    throw KumoError.invalidConfiguration("不支持的 Hysteria2 混淆类型：\(profile.obfs)")
                }
                outbound["obfs"] = ["type": obfsType, "password": profile.obfsPassword]
            }
            outbound["tls"] = tlsOptions(profile, includeUTLS: false)
        }

        return outbound
    }

    private static func addTransport(_ profile: ProxyProfile, to outbound: inout [String: Any]) {
        switch profile.transport {
        case .tcp:
            break
        case .ws:
            var ws: [String: Any] = ["type": "ws"]
            if !profile.path.isEmpty { ws["path"] = profile.path }
            if !profile.hostHeader.isEmpty {
                ws["headers"] = ["Host": profile.hostHeader]
            }
            outbound["transport"] = ws
        case .grpc:
            let service = profile.serviceName.isEmpty ? profile.path : profile.serviceName
            outbound["transport"] = ["type": "grpc", "service_name": service]
        case .http:
            var http: [String: Any] = ["type": "http"]
            if !profile.path.isEmpty { http["path"] = profile.path }
            if !profile.hostHeader.isEmpty { http["host"] = [profile.hostHeader] }
            outbound["transport"] = http
        }
    }

    private static func tlsOptions(
        _ profile: ProxyProfile,
        includeUTLS: Bool
    ) -> [String: Any] {
        var tls: [String: Any] = ["enabled": true]
        let serverName = profile.effectiveSNI
        if !serverName.isEmpty { tls["server_name"] = serverName }
        if profile.allowInsecure { tls["insecure"] = true }
        if profile.reality && profile.proto.allowsReality {
            tls["reality"] = [
                "enabled": true,
                "public_key": profile.realityPublicKey,
                "short_id": profile.realityShortID,
            ]
            tls["utls"] = [
                "enabled": true,
                "fingerprint": profile.fingerprint.isEmpty ? "chrome" : profile.fingerprint,
            ]
        } else if includeUTLS && !profile.fingerprint.isEmpty {
            let fingerprint = profile.fingerprint
            if allowedFingerprints.contains(fingerprint) {
                tls["utls"] = ["enabled": true, "fingerprint": fingerprint]
            }
        }
        return tls
    }
}
