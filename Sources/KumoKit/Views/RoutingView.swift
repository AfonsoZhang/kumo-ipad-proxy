import SwiftUI

public struct RoutingView: View {
    @ObservedObject var model: AppModel
    @KumoState private var width: CGFloat = 900

    public init(model: AppModel) {
        self.model = model
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 19) {
                PageHeader(
                    eyebrow: "Routing",
                    title: "分流",
                    subtitle: "选择流量如何离开设备。切换模式即时生效；其余规则修改会在下次连接时使用。"
                )

                if width >= 760 {
                    HStack(alignment: .top, spacing: 10) {
                        ForEach(ProxyMode.allCases) { mode in
                            ModeCard(
                                mode: mode,
                                selected: model.settings.mode == mode
                            ) {
                                if model.settings.mode != mode {
                                    model.setMode(mode)
                                    model.showToast(
                                        model.isConnected ? "已切换为\(mode.title)模式" : "已选择\(mode.title)模式",
                                        systemImage: "arrow.triangle.branch"
                                    )
                                }
                            }
                        }
                    }
                } else {
                    VStack(spacing: 10) {
                        ForEach(ProxyMode.allCases) { mode in
                            ModeCard(
                                mode: mode,
                                selected: model.settings.mode == mode
                            ) {
                                if model.settings.mode != mode {
                                    model.setMode(mode)
                                    model.showToast(
                                        model.isConnected ? "已切换为\(mode.title)模式" : "已选择\(mode.title)模式",
                                        systemImage: "arrow.triangle.branch"
                                    )
                                }
                            }
                        }
                    }
                }

                if width >= 820 {
                    HStack(alignment: .top, spacing: 16) {
                        BuiltInRulesCard(model: model)
                            .frame(maxWidth: .infinity)
                        RulePipelineCard(settings: model.settings)
                            .frame(width: 286)
                    }
                } else {
                    VStack(spacing: 16) {
                        BuiltInRulesCard(model: model)
                        RulePipelineCard(settings: model.settings)
                    }
                }

                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        Eyebrow("Custom domain lists")
                        Text("自定义域名")
                            .font(.system(size: 18, weight: .semibold, design: .rounded))
                            .foregroundStyle(KumoPalette.ink)
                    }
                    Spacer()
                    Text("domain_suffix 匹配 · 含子域名")
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(KumoPalette.inkTertiary)
                }

                if width >= 760 {
                    HStack(alignment: .top, spacing: 16) {
                        DomainListCard(model: model, kind: .direct)
                        DomainListCard(model: model, kind: .proxy)
                    }
                } else {
                    VStack(spacing: 16) {
                        DomainListCard(model: model, kind: .direct)
                        DomainListCard(model: model, kind: .proxy)
                    }
                }

                HStack(spacing: 7) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(KumoPalette.inkTertiary)
                    Text("规则按优先级从上到下匹配，首个命中生效。国内站点列表为内置常用域名，不依赖远程规则集。")
                        .font(.system(size: 10.5, weight: .regular, design: .rounded))
                        .foregroundStyle(KumoPalette.inkTertiary)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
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

// MARK: - Mode cards

private struct ModeCard: View {
    let mode: ProxyMode
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    ZStack {
                        Circle()
                            .fill(selected ? KumoPalette.accent.opacity(0.16) : KumoPalette.surfaceRaised)
                        Image(systemName: mode.systemImage)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(selected ? KumoPalette.accent : KumoPalette.inkSecondary)
                    }
                    .frame(width: 34, height: 34)
                    Spacer()
                    ZStack {
                        Circle()
                            .fill(selected ? KumoPalette.accent : Color.clear)
                        Circle()
                            .strokeBorder(selected ? KumoPalette.accent : KumoPalette.hairlineStrong, lineWidth: 1.2)
                        if selected {
                            Image(systemName: "checkmark")
                                .font(.system(size: 9, weight: .heavy))
                                .foregroundStyle(KumoPalette.accentInk)
                        }
                    }
                    .frame(width: 19, height: 19)
                }
                Text(mode.title)
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .foregroundStyle(KumoPalette.ink)
                    .padding(.top, 10)
                Text(mode.detail)
                    .font(.system(size: 11, weight: .regular, design: .rounded))
                    .foregroundStyle(KumoPalette.inkSecondary)
                    .lineSpacing(2)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
            .padding(15)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 126, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(selected ? KumoPalette.surfaceRaised : KumoPalette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(selected ? KumoPalette.accent.opacity(0.55) : KumoPalette.hairline, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(mode.title)模式")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: - Built-in rules

private struct BuiltInRulesCard: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Eyebrow("Rule switches")
                    Text("内置规则")
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(KumoPalette.ink)
                }
                Spacer()
                if model.isConnected {
                    KumoPillLabel("下次连接生效", systemImage: "arrow.clockwise",
                                  color: KumoPalette.amber, fontSize: 10)
                }
            }
            .padding(.bottom, 16)

            KumoSwitchRow(
                icon: "house.fill",
                iconTint: KumoPalette.aqua,
                title: "绕过局域网",
                detail: "私有地址、mDNS 与本地服务不进入代理",
                isOn: settingBinding(\.bypassLAN)
            )
            KumoRowDivider().padding(.vertical, 13)
            KumoSwitchRow(
                icon: "map.fill",
                iconTint: KumoPalette.accent,
                title: "国内常用站点直连",
                detail: "内置 \(SingBoxConfigBuilder.builtInDirectSuffixes.count) 个域名后缀；仅规则模式下生效",
                isOn: settingBinding(\.smartChinaDirect)
            )
            KumoRowDivider().padding(.vertical, 13)
            KumoSwitchRow(
                icon: "hand.raised.fill",
                iconTint: KumoPalette.coral,
                title: "拦截常见广告与统计",
                detail: "拒绝常见广告、追踪和分析域名；全局 / 直连模式不受影响",
                isOn: settingBinding(\.blockAds)
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .kumoCard(padding: 20, radius: 24)
    }

    private func settingBinding(_ keyPath: WritableKeyPath<AppSettings, Bool>) -> Binding<Bool> {
        Binding(
            get: { model.settings[keyPath: keyPath] },
            set: { newValue in
                guard model.settings[keyPath: keyPath] != newValue else { return }
                var next = model.settings
                next[keyPath: keyPath] = newValue
                model.updateSettings(next)
                if model.phase == .disconnected {
                    model.showToast("规则已保存", systemImage: "checkmark")
                } else {
                    model.showToast("规则已保存，重新连接后生效", systemImage: "arrow.clockwise")
                }
            }
        )
    }
}

// MARK: - Rule pipeline

private struct RulePipelineCard: View {
    let settings: AppSettings

    private struct Stage: Identifiable {
        let id = UUID()
        let title: String
        let detail: String
        let target: String
        let tint: Color
    }

    private var stages: [Stage] {
        var result: [Stage] = [
            Stage(title: "嗅探协议", detail: "从 TLS SNI / HTTP Host 恢复域名", target: "SNIFF", tint: KumoPalette.sky),
            Stage(title: "DNS 劫持", detail: "交给 sing-box DNS 模块", target: "DNS", tint: KumoPalette.sky),
            Stage(title: "直连模式", detail: "Direct 模式直接命中", target: "DIRECT", tint: KumoPalette.aqua),
            Stage(title: "全局模式", detail: "Global 模式转发到当前节点", target: "PROXY", tint: KumoPalette.accent),
        ]
        if settings.bypassLAN {
            result.append(Stage(title: "私有地址", detail: "10/8 · 192.168/16 · 本地链路", target: "DIRECT", tint: KumoPalette.aqua))
        }
        if !settings.customProxyDomains.normalizedDomainList().isEmpty {
            result.append(Stage(title: "强制代理域名", detail: "\(settings.customProxyDomains.normalizedDomainList().count) 个自定义后缀", target: "PROXY", tint: KumoPalette.accent))
        }
        if settings.blockAds {
            result.append(Stage(title: "广告与统计", detail: "常见追踪域名直接拒绝", target: "REJECT", tint: KumoPalette.coral))
        }
        if settings.smartChinaDirect {
            result.append(Stage(title: "国内常用站点", detail: "内置 \(SingBoxConfigBuilder.builtInDirectSuffixes.count) 个后缀", target: "DIRECT", tint: KumoPalette.aqua))
        }
        if !settings.customDirectDomains.normalizedDomainList().isEmpty {
            result.append(Stage(title: "强制直连域名", detail: "\(settings.customDirectDomains.normalizedDomainList().count) 个自定义后缀", target: "DIRECT", tint: KumoPalette.aqua))
        }
        result.append(Stage(title: "其余流量", detail: "规则模式兜底", target: "PROXY", tint: KumoPalette.accent))
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Eyebrow("Pipeline")
            Text("规则管线")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(KumoPalette.ink)
                .padding(.top, 4)
            Text("从上到下，首个命中生效。")
                .font(.system(size: 11, weight: .regular, design: .rounded))
                .foregroundStyle(KumoPalette.inkTertiary)
                .padding(.top, 3)
                .padding(.bottom, 12)

            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(stages.enumerated()), id: \.element.id) { index, stage in
                    HStack(alignment: .top, spacing: 9) {
                        Text("\(index + 1)")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(stage.tint)
                            .frame(width: 20, height: 20)
                            .background(Circle().fill(stage.tint.opacity(0.11)))
                            .overlay(Circle().strokeBorder(stage.tint.opacity(0.22), lineWidth: 1))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(stage.title)
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(KumoPalette.ink)
                            Text(stage.detail)
                                .font(.system(size: 10, weight: .regular, design: .rounded))
                                .foregroundStyle(KumoPalette.inkTertiary)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 4)
                        Text(stage.target)
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .tracking(0.4)
                            .foregroundStyle(stage.tint)
                            .padding(.horizontal, 6)
                            .frame(height: 19)
                            .background(Capsule().fill(stage.tint.opacity(0.09)))
                            .padding(.top, 1)
                    }
                    .padding(.vertical, 6)

                    if index < stages.count - 1 {
                        Rectangle()
                            .fill(KumoPalette.hairline)
                            .frame(width: 1, height: 5)
                            .padding(.leading, 9.5)
                            .padding(.vertical, -4)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .kumoCard(padding: 18, radius: 24)
    }
}

// MARK: - Domain list editor

private struct DomainListCard: View {
    @ObservedObject var model: AppModel
    let kind: DomainListKind
    @KumoState private var text = ""
    @KumoState private var didSeed = false

    private var stored: [String] {
        switch kind {
        case .direct: model.settings.customDirectDomains
        case .proxy: model.settings.customProxyDomains
        }
    }

    private var normalized: [String] {
        [text].normalizedDomainList()
    }

    private var changed: Bool {
        normalized != stored
    }

    private var tint: Color {
        kind == .direct ? KumoPalette.aqua : KumoPalette.accent
    }

    private var icon: String {
        kind == .direct ? "arrow.right.circle.fill" : "arrow.up.right.circle.fill"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .top, spacing: 11) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(tint.opacity(0.10))
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(tint)
                }
                .frame(width: 38, height: 38)
                VStack(alignment: .leading, spacing: 3) {
                    Text(kind.title)
                        .font(.system(size: 14.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(KumoPalette.ink)
                    Text(kind.caption)
                        .font(.system(size: 11, weight: .regular, design: .rounded))
                        .foregroundStyle(KumoPalette.inkTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                KumoPillLabel("\(stored.count)", color: tint, fontSize: 10)
            }

            ZStack(alignment: .topLeading) {
                if text.isEmpty {
                    Text(kind == .direct ? "example.cn\nexample.org" : "openai.com\nclaude.ai")
                        .font(.system(size: 12.5, weight: .regular, design: .monospaced))
                        .foregroundStyle(KumoPalette.inkTertiary.opacity(0.55))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 10)
                        .allowsHitTesting(false)
                }
                TextEditor(text: $text)
                    .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(KumoPalette.ink)
                    .lineSpacing(4)
                    .scrollContentBackground(.hidden)
                    .kumoTextInput()
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
            }
            .frame(minHeight: 108, maxHeight: 108)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(KumoPalette.canvas.opacity(0.68))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(KumoPalette.hairline, lineWidth: 1)
            )

            HStack(spacing: 8) {
                Text("\(normalized.count) 个域名·每行一个后缀")
                    .font(.system(size: 10.5, weight: .regular, design: .rounded))
                    .foregroundStyle(KumoPalette.inkTertiary)
                Spacer(minLength: 4)
                Button("重置") {
                    text = stored.joined(separator: "\n")
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .foregroundStyle(changed ? KumoPalette.inkSecondary : KumoPalette.inkTertiary.opacity(0.45))
                .disabled(!changed)

                Button("保存") {
                    if model.updateDomainList(kind, text: text) {
                        text = normalized.joined(separator: "\n")
                        if model.phase == .disconnected {
                            model.showToast("域名规则已保存", systemImage: "checkmark")
                        } else {
                            model.showToast("域名规则已保存，重新连接后生效", systemImage: "arrow.clockwise")
                        }
                    }
                }
                .buttonStyle(KumoPrimaryButtonStyle(compact: true))
                .disabled(!changed)
                .opacity(changed ? 1 : 0.38)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .kumoCard(padding: 18, radius: 24)
        .onAppear {
            if !didSeed {
                text = stored.joined(separator: "\n")
                didSeed = true
            }
        }
        .onChange(of: stored) { _, newValue in
            let joined = newValue.joined(separator: "\n")
            if normalized != newValue || text.isEmpty {
                text = joined
            }
        }
    }
}
