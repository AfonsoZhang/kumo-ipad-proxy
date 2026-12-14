import SwiftUI

public struct OnboardingOverlay: View {
    @ObservedObject var model: AppModel

    public init(model: AppModel) {
        self.model = model
    }

    public var body: some View {
        ZStack {
            Color(hex: 0x030606).opacity(0.84)
                .ignoresSafeArea()

            GeometryReader { proxy in
                let compact = proxy.size.width < 900
                if compact {
                    ScrollView {
                        compactPanel
                            .frame(maxWidth: 640)
                            .frame(maxWidth: .infinity)
                            .padding(24)
                    }
                    .scrollIndicators(.hidden)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    HStack(spacing: 0) {
                        leftPanel
                            .frame(width: 350)
                        rightPanel
                            .frame(maxWidth: .infinity)
                    }
                    .frame(width: 900, height: 566)
                    .background(
                        RoundedRectangle(cornerRadius: 30, style: .continuous)
                            .fill(KumoPalette.surface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 30, style: .continuous)
                            .strokeBorder(KumoPalette.hairlineStrong, lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                    .shadow(color: .black.opacity(0.55), radius: 40, x: 0, y: 24)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .transition(.opacity)
    }

    // MARK: - Wide panels

    private var leftPanel: some View {
        ZStack(alignment: .topLeading) {
            GeometryReader { proxy in
                ZStack {
                    LinearGradient(
                        colors: [Color(hex: 0x152520), Color(hex: 0x0A1111)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Circle()
                        .fill(KumoPalette.accent.opacity(0.17))
                        .frame(width: 360, height: 360)
                        .blur(radius: 90)
                        .offset(x: -80, y: 90)
                    Circle()
                        .strokeBorder(Color.white.opacity(0.055), lineWidth: 1)
                        .frame(width: 280, height: 280)
                        .offset(x: 40, y: -50)
                    Circle()
                        .strokeBorder(Color.white.opacity(0.04), lineWidth: 1)
                        .frame(width: 390, height: 390)
                        .offset(x: 40, y: -50)
                    Circle()
                        .strokeBorder(Color.white.opacity(0.025), lineWidth: 1)
                        .frame(width: 500, height: 500)
                        .offset(x: 40, y: -50)
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipped()
            }

            VStack(alignment: .leading, spacing: 0) {
                Eyebrow("Private tunnel", color: KumoPalette.accent.opacity(0.8))
                Spacer()
                BrandMark(size: 70)
                Text("Kumo")
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                    .tracking(-1.6)
                    .foregroundStyle(KumoPalette.ink)
                    .padding(.top, 15)
                Text("The quiet proxy\nworkspace.")
                    .font(.system(size: 20, weight: .medium, design: .rounded))
                    .foregroundStyle(KumoPalette.inkSecondary)
                    .lineSpacing(3)
                    .padding(.top, 5)
                Spacer()
                HStack(spacing: 6) {
                    KumoPillLabel("sing-box \(KumoConstants.engineVersion)", color: KumoPalette.accent, fontSize: 9.5)
                    KumoPillLabel("Full TUN", color: KumoPalette.aqua, fontSize: 9.5)
                    KumoPillLabel("iPadOS 17+", color: KumoPalette.inkSecondary, fontSize: 9.5)
                }
            }
            .padding(30)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(KumoPalette.hairline)
                .frame(width: 1)
        }
    }

    private var rightPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Eyebrow("Welcome to Kumo", color: KumoPalette.accent.opacity(0.82))
            Text("你的 iPad\n代理工作台")
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .tracking(-0.7)
                .foregroundStyle(KumoPalette.ink)
                .lineSpacing(1)
                .padding(.top, 8)
            Text("像 Clash Verge 一样配置节点、分流与规则，但为触控和每天的使用重新设计。")
                .font(.system(size: 13, weight: .regular, design: .rounded))
                .foregroundStyle(KumoPalette.inkSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)

            VStack(alignment: .leading, spacing: 13) {
                feature(
                    icon: "bolt.fill",
                    tint: KumoPalette.accent,
                    title: "Miya IP，一步接入",
                    detail: "SOCKS5、HTTP、Shadowsocks 与常见加密协议"
                )
                feature(
                    icon: "link",
                    tint: KumoPalette.aqua,
                    title: "订阅与分享链接",
                    detail: "Clash YAML、Base64 订阅、v2rayN 链接都能粘贴导入"
                )
                feature(
                    icon: "waveform.path.ecg",
                    tint: KumoPalette.sky,
                    title: "看得见的流量",
                    detail: "规则 / 全局 / 直连，实时速率与核心日志随手可查"
                )
            }
            .padding(.top, 22)

            Spacer(minLength: 14)

            HStack(spacing: 8) {
                Button {
                    completeAndOpen { model.openMiyaProfile() }
                } label: {
                    Label("添加 Miya IP", systemImage: "plus")
                }
                .buttonStyle(KumoPrimaryButtonStyle())

                Button {
                    completeAndOpen { model.openImport() }
                } label: {
                    Label("导入节点", systemImage: "square.and.arrow.down")
                }
                .buttonStyle(KumoSoftButtonStyle())

                Spacer(minLength: 4)

                Button("稍后配置") {
                    completeAndOpen { model.route = .nodes }
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(KumoPalette.inkSecondary)
                .padding(.horizontal, 4)
            }

            HStack(spacing: 6) {
                Image(systemName: "lock")
                    .font(.system(size: 9, weight: .semibold))
                Text("配置保存在本机 · 无账号 · 无遥测")
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
            }
            .foregroundStyle(KumoPalette.inkTertiary)
            .padding(.top, 15)
        }
        .padding(.leading, 34)
        .padding(.trailing, 30)
        .padding(.vertical, 30)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: - Compact panel

    private var compactPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                BrandMark(size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Eyebrow("Welcome to Kumo", color: KumoPalette.accent.opacity(0.82))
                    Text("你的 iPad 代理工作台")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(KumoPalette.ink)
                }
            }
            Text("像 Clash Verge 一样配置节点、分流与规则，但为触控和每天的使用重新设计。")
                .font(.system(size: 13, weight: .regular, design: .rounded))
                .foregroundStyle(KumoPalette.inkSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16)

            VStack(alignment: .leading, spacing: 13) {
                feature(icon: "bolt.fill", tint: KumoPalette.accent, title: "Miya IP，一步接入",
                        detail: "SOCKS5、HTTP、Shadowsocks 与常见加密协议")
                feature(icon: "link", tint: KumoPalette.aqua, title: "订阅与分享链接",
                        detail: "Clash YAML、Base64 订阅、v2rayN 链接都能粘贴导入")
                feature(icon: "waveform.path.ecg", tint: KumoPalette.sky, title: "看得见的流量",
                        detail: "规则 / 全局 / 直连，实时速率与核心日志随手可查")
            }
            .padding(.top, 20)

            HStack(spacing: 8) {
                Button {
                    completeAndOpen { model.openMiyaProfile() }
                } label: {
                    Label("添加 Miya IP", systemImage: "plus")
                }
                .buttonStyle(KumoPrimaryButtonStyle())

                Button {
                    completeAndOpen { model.openImport() }
                } label: {
                    Label("导入节点", systemImage: "square.and.arrow.down")
                }
                .buttonStyle(KumoSoftButtonStyle())
            }
            .padding(.top, 22)

            Button("稍后配置") {
                completeAndOpen { model.route = .nodes }
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .foregroundStyle(KumoPalette.inkSecondary)
            .padding(.top, 13)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(KumoPalette.surface))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(KumoPalette.hairlineStrong, lineWidth: 1))
    }

    // MARK: - Helpers

    private func feature(icon: String, tint: Color, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(tint.opacity(0.11))
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(KumoPalette.ink)
                Text(detail)
                    .font(.system(size: 11, weight: .regular, design: .rounded))
                    .foregroundStyle(KumoPalette.inkTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func completeAndOpen(_ action: @escaping () -> Void) {
        var next = model.settings
        next.onboardingComplete = true
        model.updateSettings(next)
        action()
    }
}
