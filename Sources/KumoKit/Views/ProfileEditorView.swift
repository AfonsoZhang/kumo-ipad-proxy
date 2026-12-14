import SwiftUI

public struct ProfileEditorView: View {
    @ObservedObject var model: AppModel
    @StateObject private var form: ProfileEditorState
    let isNew: Bool

    public init(model: AppModel, initial: ProxyProfile) {
        self.model = model
        self.isNew = !model.profiles.contains(where: { $0.id == initial.id })
        _form = StateObject(wrappedValue: ProfileEditorState(draft: initial))
    }

    public var body: some View {
        VStack(spacing: 0) {
            header
            KumoRowDivider()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if isNew { miyaCallout }
                    protocolSection
                    addressSection
                    authenticationSection
                    if form.draft.proto.usesTransport { transportSection }
                    if showsTLSSection { tlsSection }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 18)
            }
            .scrollIndicators(.hidden)
            KumoRowDivider()
            footer
        }
    }

    // MARK: - Header / footer

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(KumoPalette.accent.opacity(0.11))
                Image(systemName: isNew ? "plus" : "pencil")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(KumoPalette.accent)
            }
            .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 3) {
                Eyebrow(isNew ? "New profile" : "Edit profile")
                Text(isNew ? "添加节点" : "编辑节点")
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .foregroundStyle(KumoPalette.ink)
            }

            Spacer()

            Button {
                model.dismissModal()
            } label: {
                Image(systemName: "xmark")
            }
            .buttonStyle(KumoIconButtonStyle(size: 34))
            .accessibilityLabel("关闭")
        }
        .padding(.horizontal, 22)
        .frame(height: 74)
    }

    private var footer: some View {
        HStack(spacing: 10) {
            if let message = form.errorText {
                HStack(alignment: .top, spacing: 5) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 10, weight: .semibold))
                    Text(message)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(KumoPalette.coral)
                .layoutPriority(1)
            } else {
                Text(isNew ? "保存后可回到总览连接。" : "修改会在下次连接时生效。")
                    .font(.system(size: 11, weight: .regular, design: .rounded))
                    .foregroundStyle(KumoPalette.inkTertiary)
            }
            Spacer(minLength: 8)
            Button("取消") {
                model.dismissModal()
            }
            .buttonStyle(KumoSoftButtonStyle(height: 38))
            Button(isNew ? "添加节点" : "保存修改") {
                save()
            }
            .buttonStyle(KumoPrimaryButtonStyle())
        }
        .padding(.horizontal, 22)
        .frame(height: 66)
    }

    // MARK: - Hints

    private var miyaCallout: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(KumoPalette.accent.opacity(0.12))
                Image(systemName: "bolt.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(KumoPalette.accent)
            }
            .frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 4) {
                Text("Miya IP 快速填写")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(KumoPalette.ink)
                Text("协议选 SOCKS5，填入服务商提供的 IP、端口和账号密码；也可直接粘贴 socks5:// 链接或「IP:端口:账号:密码」。")
                    .font(.system(size: 11.5, weight: .regular, design: .rounded))
                    .foregroundStyle(KumoPalette.inkSecondary)
                    .lineSpacing(2.5)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 6)
            Button {
                pasteFromClipboard()
            } label: {
                Label("从剪贴板填入", systemImage: "doc.on.clipboard")
            }
            .buttonStyle(KumoSoftButtonStyle(
                foreground: KumoPalette.accent,
                background: KumoPalette.accent.opacity(0.09),
                stroke: KumoPalette.accent.opacity(0.22),
                height: 33,
                horizontal: 11
            ))
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 17, style: .continuous).fill(KumoPalette.accent.opacity(0.045)))
        .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous).strokeBorder(KumoPalette.accent.opacity(0.16), lineWidth: 1))
    }

    // MARK: - Protocol

    private var protocolSection: some View {
        section("协议", hint: "选择节点提供的协议") {
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 4),
                spacing: 7
            ) {
                ForEach(ProxyProtocol.allCases) { proto in
                    ProtocolOptionButton(proto: proto, selected: form.draft.proto == proto) {
                        chooseProtocol(proto)
                    }
                }
            }
        }
    }

    private var addressSection: some View {
        section("地址", hint: "名称与接入点") {
            VStack(alignment: .leading, spacing: 11) {
                KumoField(
                    "节点名称",
                    placeholder: "例如 Miya IP · 住宅",
                    text: $form.draft.name
                )
                HStack(alignment: .top, spacing: 11) {
                    KumoField(
                        "服务器 IP 或域名",
                        placeholder: form.draft.proto == .socks5 ? "例如 203.0.113.24" : "例如 edge.example.com",
                        text: $form.draft.host,
                        hint: form.draft.proto == .socks5 ? "Miya IP 等服务商会提供接入 IP 与端口。" : nil,
                        monospaced: true
                    )
                    KumoField("端口", placeholder: "\(form.draft.proto.defaultPort)", text: $form.portText, monospaced: true)
                        .frame(width: 108)
                }
            }
        }
    }

    // MARK: - Auth

    @ViewBuilder
    private var authenticationSection: some View {
        switch form.draft.proto {
        case .socks5, .http:
            section("认证", hint: "如果服务商要求") {
                HStack(alignment: .top, spacing: 11) {
                    KumoField("用户名", placeholder: "可选，例如 Miya IP 账号", text: $form.draft.username, monospaced: true)
                    KumoField("密码", placeholder: "可选", text: $form.draft.password, isSecure: true)
                }
            }

        case .shadowsocks:
            section("认证", hint: "服务商提供的加密参数") {
                HStack(alignment: .top, spacing: 11) {
                    KumoSelectField(
                        "加密方式",
                        selection: $form.draft.cipher,
                        options: shadowsocksMethods
                    )
                    KumoField("密码", placeholder: "Shadowsocks 密码", text: $form.draft.password, isSecure: true)
                }
            }

        case .vmess:
            section("认证", hint: "服务端 UUID") {
                VStack(alignment: .leading, spacing: 11) {
                    KumoField("UUID", placeholder: "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx", text: $form.draft.uuid, monospaced: true)
                    HStack(alignment: .top, spacing: 11) {
                        KumoSelectField(
                            "VMess 加密",
                            selection: $form.draft.cipher,
                            options: ["auto", "none", "zero", "aes-128-gcm", "chacha20-poly1305", "aes-128-cfb"]
                        )
                        KumoField("Alter ID", placeholder: "0", text: $form.alterIDText, monospaced: true)
                            .frame(width: 124)
                    }
                }
            }

        case .vless:
            section("认证", hint: "VLESS 使用 UUID") {
                VStack(alignment: .leading, spacing: 11) {
                    KumoField("UUID", placeholder: "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx", text: $form.draft.uuid, monospaced: true)
                    KumoField(
                        "Flow（可选）",
                        placeholder: "xtls-rprx-vision",
                        text: $form.draft.flow,
                        hint: "常见值为 xtls-rprx-vision；不需要时留空。",
                        monospaced: true
                    )
                }
            }

        case .trojan:
            section("认证", hint: "Trojan 密码") {
                KumoField("密码", placeholder: "Trojan 密码", text: $form.draft.password, isSecure: true)
            }

        case .hysteria2:
            section("认证与混淆", hint: "Hysteria2 始终使用 TLS") {
                VStack(alignment: .leading, spacing: 11) {
                    KumoField("密码", placeholder: "Hysteria2 密码", text: $form.draft.password, isSecure: true)
                    HStack(alignment: .top, spacing: 11) {
                        KumoSelectField(
                            "混淆",
                            selection: $form.draft.obfs,
                            options: ["", "salamander", "gecko"],
                            titles: ["": "无", "salamander": "Salamander", "gecko": "Gecko"]
                        )
                        if !form.draft.obfs.isEmpty {
                            KumoField("混淆密码", placeholder: "obfs-password", text: $form.draft.obfsPassword, isSecure: true)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Transport

    private var transportSection: some View {
        section("传输", hint: "与服务器配置保持一致") {
            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 7) {
                    ForEach(TransportKind.allCases) { kind in
                        TransportOptionButton(
                            kind: kind,
                            selected: form.draft.transport == kind
                        ) {
                            chooseTransport(kind)
                        }
                    }
                }

                switch form.draft.transport {
                case .tcp:
                    Text("TCP 直连传输。TLS 可在此下方单独开启。")
                        .font(.system(size: 11, weight: .regular, design: .rounded))
                        .foregroundStyle(KumoPalette.inkTertiary)
                case .ws:
                    HStack(alignment: .top, spacing: 11) {
                        KumoField("WebSocket 路径", placeholder: "/ws", text: $form.draft.path, monospaced: true)
                        KumoField("Host 请求头（可选）", placeholder: "cdn.example.com", text: $form.draft.hostHeader, monospaced: true)
                    }
                case .grpc:
                    KumoField("Service name", placeholder: "例如 grpc-svc", text: $form.draft.serviceName, monospaced: true)
                case .http:
                    HStack(alignment: .top, spacing: 11) {
                        KumoField("HTTP 路径", placeholder: "/", text: $form.draft.path, monospaced: true)
                        KumoField("Host 请求头（可选）", placeholder: "cdn.example.com", text: $form.draft.hostHeader, monospaced: true)
                    }
                }
            }
        }
    }

    // MARK: - TLS

    private var showsTLSSection: Bool {
        form.draft.proto == .http || form.draft.proto == .hysteria2 || form.draft.proto.usesTransport
    }

    private var tlsToggleBinding: Binding<Bool> {
        Binding(
            get: { form.draft.tls || form.draft.reality || form.draft.proto == .hysteria2 },
            set: { newValue in
                form.draft.tls = newValue
                if !newValue { form.draft.reality = false }
            }
        )
    }

    private var tlsSection: some View {
        section("TLS", hint: form.draft.proto == .hysteria2 ? "Hysteria2 已强制启用" : "证书与伪装") {
            VStack(alignment: .leading, spacing: 12) {
                if form.draft.proto != .hysteria2 {
                    editorToggle(
                        title: form.draft.proto == .http ? "HTTPS 上游" : "TLS 加密",
                        detail: form.draft.proto == .http ? "通过 TLS 连接 HTTPS 代理" : "使用 TLS 保护与服务器的连接",
                        isOn: tlsToggleBinding
                    )
                }

                if form.draft.proto == .vless {
                    editorToggle(
                        title: "REALITY",
                        detail: "使用 REALITY 代替传统证书校验",
                        isOn: Binding(
                            get: { form.draft.reality },
                            set: { newValue in
                                form.draft.reality = newValue
                                if newValue { form.draft.tls = true }
                            }
                        )
                    )
                }

                if form.draft.effectiveTLS || (form.draft.proto == .http && form.draft.tls) {
                    HStack(alignment: .top, spacing: 11) {
                        KumoField(
                            "SNI / Server Name",
                            placeholder: form.draft.host.isEmpty ? "example.com" : form.draft.host,
                            text: $form.draft.sni,
                            hint: "留空则使用服务器地址。",
                            monospaced: true
                        )
                        if showsFingerprint {
                            KumoField(
                                "uTLS 指纹（可选）",
                                placeholder: "chrome",
                                text: $form.draft.fingerprint,
                                hint: "推荐 chrome；留空则不用 uTLS。",
                                monospaced: true
                            )
                            .frame(width: 184)
                        }
                    }

                    editorToggle(
                        title: "允许不安全证书",
                        detail: "跳过证书校验，仅在你信任该服务器时开启",
                        isOn: $form.draft.allowInsecure
                    )

                    if form.draft.proto == .vless && form.draft.reality {
                        HStack(alignment: .top, spacing: 11) {
                            KumoField(
                                "REALITY 公钥",
                                placeholder: "pbk，由服务端提供",
                                text: $form.draft.realityPublicKey,
                                monospaced: true
                            )
                            KumoField(
                                "Short ID",
                                placeholder: "可选，例如 a1b2c3d4",
                                text: $form.draft.realityShortID,
                                monospaced: true
                            )
                            .frame(width: 172)
                        }
                    }
                }
            }
        }
    }

    private var showsFingerprint: Bool {
        form.draft.proto == .vmess || form.draft.proto == .vless || form.draft.proto == .trojan
    }

    // MARK: - Building blocks

    private func section<Content: View>(
        _ title: String,
        hint: String? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(KumoPalette.ink)
                if let hint {
                    Text(hint)
                        .font(.system(size: 10.5, weight: .regular, design: .rounded))
                        .foregroundStyle(KumoPalette.inkTertiary)
                }
                Spacer(minLength: 0)
            }
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(KumoPalette.surfaceRaised.opacity(0.62))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(KumoPalette.hairline, lineWidth: 1)
        )
    }

    private func editorToggle(title: String, detail: String, isOn: Binding<Bool>) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(KumoPalette.ink)
                Text(detail)
                    .font(.system(size: 10.5, weight: .regular, design: .rounded))
                    .foregroundStyle(KumoPalette.inkTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 10)
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(KumoPalette.accent)
        }
    }

    // MARK: - Actions

    private var shadowsocksMethods: [String] {
        [
            "aes-256-gcm", "aes-128-gcm", "aes-192-gcm", "chacha20-ietf-poly1305",
            "xchacha20-ietf-poly1305", "2022-blake3-aes-128-gcm", "2022-blake3-aes-256-gcm",
            "2022-blake3-chacha20-poly1305", "aes-256-ctr", "aes-128-ctr",
            "aes-256-cfb", "aes-128-cfb", "chacha20-ietf", "xchacha20", "rc4-md5", "none",
        ]
    }

    private func chooseProtocol(_ proto: ProxyProtocol) {
        guard form.draft.proto != proto else { return }
        let old = form.draft.proto
        if let port = Int(form.portText), port == old.defaultPort {
            form.portText = String(proto.defaultPort)
        }
        form.draft.proto = proto
        form.errorText = nil
        if !proto.allowsReality {
            form.draft.reality = false
            form.draft.realityPublicKey = ""
            form.draft.realityShortID = ""
        }
        if !proto.usesTransport {
            form.draft.transport = .tcp
            form.draft.path = ""
            form.draft.hostHeader = ""
            form.draft.serviceName = ""
        }
        switch proto {
        case .shadowsocks:
            form.draft.cipher = "aes-256-gcm"
            form.draft.tls = false
        case .vmess:
            form.draft.cipher = "auto"
            form.draft.tls = true
        case .vless:
            form.draft.cipher = "auto"
            form.draft.tls = true
        case .trojan:
            form.draft.tls = true
        case .hysteria2:
            form.draft.tls = true
        case .socks5, .http:
            form.draft.tls = false
            form.draft.fingerprint = ""
        }
    }

    private func chooseTransport(_ kind: TransportKind) {
        guard form.draft.transport != kind else { return }
        form.draft.transport = kind
        if kind == .ws, form.draft.path.isEmpty { form.draft.path = "/" }
        if kind == .grpc, form.draft.serviceName.isEmpty, form.draft.path.hasPrefix("/") == false {
            form.draft.serviceName = form.draft.path
        }
    }

    private func pasteFromClipboard() {
        guard let raw = KumoClipboard.string?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            form.errorText = "剪贴板中没有文本"
            return
        }
        do {
            var parsed: ProxyProfile
            if raw.contains("://") {
                parsed = try ProxyLinkParser.parse(raw)
            } else if let quick = ProxyLinkParser.parseQuickHostLine(raw) {
                parsed = quick
            } else {
                form.errorText = "剪贴板中没有可识别的代理链接或「IP:端口:账号:密码」"
                return
            }
            parsed.normalize()
            if let error = parsed.validationError {
                form.errorText = "剪贴板内容不是完整节点：\(error)"
                return
            }
            form.draft = parsed
            form.portText = String(parsed.port)
            form.alterIDText = String(parsed.alterID)
            form.errorText = nil
        } catch {
            form.errorText = error.localizedDescription
        }
    }

    private func save() {
        var candidate = form.draft
        candidate.port = Int(form.portText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
        candidate.alterID = Int(form.alterIDText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
        candidate.normalize()
        if let error = candidate.validationError {
            form.errorText = error
            return
        }
        if model.saveProfile(candidate) {
            form.errorText = nil
        } else {
            form.errorText = model.errorMessage ?? "无法保存节点"
        }
    }
}

// MARK: - Small option controls

private struct ProtocolOptionButton: View {
    let proto: ProxyProtocol
    let selected: Bool
    let action: () -> Void

    var body: some View {
        let tint = KumoPalette.tint(for: proto)
        Button(action: action) {
            HStack(spacing: 6) {
                Text(proto.shortCode)
                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                    .foregroundStyle(selected ? KumoPalette.accentInk : tint)
                    .frame(minWidth: 20, minHeight: 20)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(selected ? KumoPalette.accent : tint.opacity(0.12))
                    )
                Text(proto.title)
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(selected ? KumoPalette.accentInk : KumoPalette.inkSecondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 9)
            .frame(height: 38)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(selected ? KumoPalette.accent : KumoPalette.surfaceRaised)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(selected ? Color.clear : KumoPalette.hairline, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(proto.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct TransportOptionButton: View {
    let kind: TransportKind
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(kind.title)
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .foregroundStyle(selected ? KumoPalette.accent : KumoPalette.inkSecondary)
                .frame(maxWidth: .infinity)
                .frame(height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(selected ? KumoPalette.accent.opacity(0.11) : KumoPalette.surfaceRaised)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(selected ? KumoPalette.accent.opacity(0.48) : KumoPalette.hairline, lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}


/// Local editor form state. Using SwiftUI's own StateObject means nested bindings such as
/// `$form.draft.host` stay reactive without relying on SwiftUI's command-line macro plugin.
@MainActor
final class ProfileEditorState: ObservableObject {
    @Published var draft: ProxyProfile
    @Published var portText: String
    @Published var alterIDText: String
    @Published var errorText: String?

    init(draft: ProxyProfile) {
        self.draft = draft
        self.portText = String(draft.port)
        self.alterIDText = String(draft.alterID)
        self.errorText = nil
    }
}
