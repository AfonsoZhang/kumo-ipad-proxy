import SwiftUI

public struct SettingsView: View {
    @ObservedObject var model: AppModel
    @KumoState private var width: CGFloat = 900

    public init(model: AppModel) {
        self.model = model
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 19) {
                PageHeader(
                    eyebrow: "Settings",
                    title: "设置",
                    subtitle: "快速上手、核心信息与诊断。Kumo 的配置和流量数据都留在你的设备上。"
                )

                if width >= 820 {
                    HStack(alignment: .top, spacing: 16) {
                        VStack(spacing: 16) {
                            QuickStartCard()
                            CoreInfoCard(model: model)
                            PrivacyCard()
                        }
                        VStack(spacing: 16) {
                            AboutCard()
                            DiagnosticsCard(model: model)
                        }
                    }
                } else {
                    VStack(spacing: 16) {
                        AboutCard()
                        QuickStartCard()
                        CoreInfoCard(model: model)
                        PrivacyCard()
                        DiagnosticsCard(model: model)
                    }
                }

                Text("Kumo 是独立开源客户端，与 Miya IP 或其他代理服务商没有隶属关系。请遵守你所在地区的法律法规及服务条款。")
                    .font(.system(size: 10.5, weight: .regular, design: .rounded))
                    .foregroundStyle(KumoPalette.inkTertiary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 2)
            }
            .padding(.horizontal, 28)
            .padding(.top, 28)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(WidthReader { width = $0 })
        }
        .scrollIndicators(.hidden)
    }
}

// MARK: - About

private struct AboutCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 13) {
                BrandMark(size: 52)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Kumo")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .tracking(-0.3)
                        .foregroundStyle(KumoPalette.ink)
                    Text("代理工作台 for iPad")
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                        .foregroundStyle(KumoPalette.inkSecondary)
                }
                Spacer()
                KumoPillLabel("v1.0", color: KumoPalette.accent, fontSize: 10)
            }

            Text("像 Clash Verge 一样配置节点、分流和规则，但为触控与安静的日常使用重新设计。配置在本地完成，连接由 sing-box 核心承载。")
                .font(.system(size: 12.5, weight: .regular, design: .rounded))
                .foregroundStyle(KumoPalette.inkSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 7) {
                KumoPillLabel("iPadOS 17+", systemImage: "ipad", color: KumoPalette.aqua, fontSize: 10)
                KumoPillLabel("无账号", systemImage: "person.crop.circle.badge.xmark", color: KumoPalette.inkSecondary, fontSize: 10)
                KumoPillLabel("无遥测", systemImage: "eye.slash", color: KumoPalette.inkSecondary, fontSize: 10)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .kumoCard(padding: 20, radius: 24)
    }
}

// MARK: - Quick start

private struct QuickStartCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Eyebrow("Quick start")
            Text("三步开始使用")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(KumoPalette.ink)
                .padding(.top, 4)
                .padding(.bottom, 15)

            step(
                number: "01",
                title: "添加 Miya IP 或任意节点",
                detail: "在「节点」页点「添加节点」，选择 SOCKS5，填入 Miya IP 提供的 IP、端口、用户名与密码。也支持直接粘贴分享链接、Base64 订阅或 Clash YAML。"
            )
            KumoRowDivider().padding(.vertical, 13)
            step(
                number: "02",
                title: "允许 VPN 配置",
                detail: "首次连接时 iPad 会请求添加 VPN 配置。允许后，系统会显示 VPN 标识，状态栏会出现 VPN 图标。"
            )
            KumoRowDivider().padding(.vertical, 13)
            step(
                number: "03",
                title: "回到总览，连接",
                detail: "轻触圆环即刻连接。规则模式下，局域网与国内常用站点直连，其他流量走当前节点；模式可以随时切换，即时生效。"
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .kumoCard(padding: 20, radius: 24)
    }

    private func step(number: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number)
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .foregroundStyle(KumoPalette.accent)
                .frame(width: 32, height: 26)
                .background(Capsule().fill(KumoPalette.accent.opacity(0.10)))
                .overlay(Capsule().strokeBorder(KumoPalette.accent.opacity(0.20), lineWidth: 1))
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(KumoPalette.ink)
                Text(detail)
                    .font(.system(size: 11.5, weight: .regular, design: .rounded))
                    .foregroundStyle(KumoPalette.inkSecondary)
                    .lineSpacing(2.5)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - Core info

private struct CoreInfoCard: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Eyebrow("Engine")
                    Text("核心与隧道")
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(KumoPalette.ink)
                }
                Spacer()
                Button {
                    Task {
                        await model.refreshTunnelState()
                        model.showToast("已刷新 VPN 状态", systemImage: "arrow.clockwise")
                    }
                } label: {
                    Label("刷新状态", systemImage: "arrow.clockwise")
                }
                .buttonStyle(KumoSoftButtonStyle(height: 31, horizontal: 11))
            }
            .padding(.bottom, 14)

            infoRow(icon: "shippingbox.fill", tint: KumoPalette.aqua, title: "代理核心", value: "sing-box \(KumoConstants.engineVersion)")
            KumoRowDivider().padding(.vertical, 11)
            infoRow(icon: "network", tint: KumoPalette.accent, title: "隧道类型", value: "Full TUN")
            KumoRowDivider().padding(.vertical, 11)
            infoRow(icon: "key.horizontal.fill", tint: KumoPalette.amber, title: "控制通道", value: "本机回环 · 已认证")
            KumoRowDivider().padding(.vertical, 11)
            infoRow(icon: "externaldrive.fill", tint: KumoPalette.sky, title: "配置存储", value: "App Group · 本地 JSON")
            KumoRowDivider().padding(.vertical, 11)
            infoRow(icon: "list.bullet.rectangle", tint: KumoPalette.inkSecondary, title: "当前会话", value: "\(model.phase.title) · \(model.settings.mode.title)模式")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .kumoCard(padding: 20, radius: 24)
    }

    private func infoRow(icon: String, tint: Color, title: String, value: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 24, height: 24)
                .background(Circle().fill(tint.opacity(0.09)))
            Text(title)
                .font(.system(size: 12.5, weight: .medium, design: .rounded))
                .foregroundStyle(KumoPalette.inkSecondary)
            Spacer(minLength: 10)
            Text(value)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(KumoPalette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
    }
}

// MARK: - Privacy

private struct PrivacyCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow("Privacy")
            Text("隐私与凭据")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(KumoPalette.ink)

            point("Node credentials never leave this device.", "节点凭据只写入本机 App Group 容器，不发送到任何 Kumo 服务器。", icon: "lock.fill", tint: KumoPalette.accent)
            point("No account, no analytics SDK, no telemetry.", "没有账号系统、分析 SDK 或遥测上报。", icon: "eye.slash.fill", tint: KumoPalette.aqua)
            point("Subscriptions are fetched only when you ask.", "订阅链接只在点击获取时访问，不会在后台轮询。", icon: "arrow.down.circle.fill", tint: KumoPalette.sky)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .kumoCard(padding: 20, radius: 24)
    }

    private func point(_ title: String, _ detail: String, icon: String, tint: Color) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 24, height: 24)
                .background(Circle().fill(tint.opacity(0.09)))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(KumoPalette.ink)
                Text(detail)
                    .font(.system(size: 11, weight: .regular, design: .rounded))
                    .foregroundStyle(KumoPalette.inkTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - Diagnostics

private struct DiagnosticsCard: View {
    @ObservedObject var model: AppModel

    private var diagnosticText: String {
        """
        Kumo 1.0 (1)
        core: sing-box \(KumoConstants.engineVersion) / Libbox
        app: \(KumoConstants.appBundleIdentifier)
        tunnel: \(KumoConstants.tunnelBundleIdentifier)
        app-group: \(KumoConstants.appGroupIdentifier)
        phase: \(model.phase.title) / \(model.settings.mode.rawValue)
        profiles: \(model.profiles.count)
        """
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Eyebrow("Diagnostics")
                    Text("诊断信息")
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(KumoPalette.ink)
                }
                Spacer()
                Button {
                    KumoClipboard.set(diagnosticText)
                    model.showToast("诊断信息已复制", systemImage: "doc.on.doc")
                } label: {
                    Label("复制", systemImage: "doc.on.doc")
                }
                .buttonStyle(KumoSoftButtonStyle(height: 31, horizontal: 11))
            }

            VStack(alignment: .leading, spacing: 7) {
                diagnosticLine("app", KumoConstants.appBundleIdentifier)
                diagnosticLine("tunnel", KumoConstants.tunnelBundleIdentifier)
                diagnosticLine("group", KumoConstants.appGroupIdentifier)
                diagnosticLine("core", "sing-box \(KumoConstants.engineVersion)")
                diagnosticLine("phase", "\(model.phase.title) · \(model.settings.mode.rawValue)")
                diagnosticLine("nodes", "\(model.profiles.count)")
            }
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(KumoPalette.canvas.opacity(0.62)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(KumoPalette.hairline, lineWidth: 1))

            Text("Libbox / sing-box 依据 GPL-3.0-or-later 使用，完整声明见随附 THIRD_PARTY_NOTICES.md。")
                .font(.system(size: 10.5, weight: .regular, design: .rounded))
                .foregroundStyle(KumoPalette.inkTertiary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .kumoCard(padding: 20, radius: 24)
    }

    private func diagnosticLine(_ key: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(key)
                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                .foregroundStyle(KumoPalette.inkTertiary)
                .frame(width: 48, alignment: .leading)
            Text(value)
                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(KumoPalette.inkSecondary)
                .textSelection(.enabled)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }
}
