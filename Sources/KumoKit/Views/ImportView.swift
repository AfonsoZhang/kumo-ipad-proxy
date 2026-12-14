import SwiftUI

private enum ImportTab: String, CaseIterable, Identifiable {
    case paste
    case subscription

    var id: String { rawValue }

    var title: String {
        switch self {
        case .paste: "粘贴内容"
        case .subscription: "订阅链接"
        }
    }

    var systemImage: String {
        switch self {
        case .paste: "doc.on.clipboard"
        case .subscription: "link"
        }
    }
}

public struct ImportView: View {
    @ObservedObject var model: AppModel
    @KumoState private var tab: ImportTab = .paste
    @KumoState private var text = ""
    @KumoState private var subscriptionURL = ""
    @KumoState private var result: SubscriptionImport?
    @KumoState private var errorText: String?
    @KumoState private var isWorking = false

    public init(model: AppModel) {
        self.model = model
    }

    public var body: some View {
        VStack(spacing: 0) {
            header
            KumoRowDivider()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("支持 v2rayN / Clash 分享链接、Base64 订阅、Clash YAML，以及「IP:端口:账号:密码」纯文本。解析和导入都在本机完成。")
                        .font(.system(size: 12, weight: .regular, design: .rounded))
                        .foregroundStyle(KumoPalette.inkSecondary)
                        .lineSpacing(2.5)
                        .fixedSize(horizontal: false, vertical: true)

                    tabBar

                    switch tab {
                    case .paste:
                        pastePane
                    case .subscription:
                        subscriptionPane
                    }

                    if let errorText {
                        errorBanner(errorText)
                    }

                    if let result {
                        ImportPreviewCard(result: result) {
                            apply(result)
                        }
                    }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 18)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(KumoPalette.aqua.opacity(0.11))
                Image(systemName: "square.and.arrow.down")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(KumoPalette.aqua)
            }
            .frame(width: 38, height: 38)
            VStack(alignment: .leading, spacing: 3) {
                Eyebrow("Import")
                Text("导入节点")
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

    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(ImportTab.allCases) { option in
                Button {
                    guard tab != option else { return }
                    tab = option
                    result = nil
                    errorText = nil
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: option.systemImage)
                            .font(.system(size: 11, weight: .semibold))
                        Text(option.title)
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(tab == option ? KumoPalette.ink : KumoPalette.inkSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 34)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(tab == option ? KumoPalette.surfaceRaised : Color.clear)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(tab == option ? KumoPalette.hairlineStrong : Color.clear, lineWidth: 1)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(KumoPalette.canvas.opacity(0.6)))
        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(KumoPalette.hairline, lineWidth: 1))
    }

    private var pastePane: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("粘贴内容")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(KumoPalette.inkSecondary)
                Spacer()
                if !text.isEmpty {
                    Button("清空") {
                        text = ""
                        result = nil
                        errorText = nil
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(KumoPalette.inkTertiary)
                }
            }
            ZStack(alignment: .topLeading) {
                if text.isEmpty {
                    Text(verbatim: "socks5://user:pass@203.0.113.24:1080#Miya IP\n203.0.113.25:1080:user:pass\nvless://UUID@example.com:443?security=reality&…#节点\nvmess://…")
                        .font(.system(size: 12, weight: .regular, design: .monospaced))
                        .foregroundStyle(KumoPalette.inkTertiary.opacity(0.52))
                        .lineSpacing(4)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 12)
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
            .frame(height: 172)
            .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(KumoPalette.canvas.opacity(0.68)))
            .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(KumoPalette.hairlineStrong, lineWidth: 1))

            HStack(spacing: 9) {
                Button {
                    if let clipboard = KumoClipboard.string {
                        text = clipboard
                        result = nil
                        errorText = nil
                    } else {
                        errorText = "剪贴板中没有文本"
                    }
                } label: {
                    Label("从剪贴板粘贴", systemImage: "doc.on.clipboard")
                }
                .buttonStyle(KumoSoftButtonStyle())

                Spacer()

                Button {
                    parsePasted()
                } label: {
                    Label("解析预览", systemImage: "eye")
                }
                .buttonStyle(KumoPrimaryButtonStyle())
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .opacity(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.42 : 1)
            }
        }
    }

    private var subscriptionPane: some View {
        VStack(alignment: .leading, spacing: 12) {
            KumoField(
                "订阅 URL",
                placeholder: "https://example.com/subscription",
                text: $subscriptionURL,
                hint: "地址可返回分享链接列表、Base64 订阅或带 proxies 区块的 Clash YAML。",
                monospaced: true
            )
            HStack {
                Text("仅在你点击按钮时下载一次，不会在后台轮询。")
                    .font(.system(size: 10.5, weight: .regular, design: .rounded))
                    .foregroundStyle(KumoPalette.inkTertiary)
                Spacer(minLength: 8)
                Button {
                    fetchAndParse()
                } label: {
                    HStack(spacing: 6) {
                        if isWorking {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(KumoPalette.accentInk)
                        } else {
                            Image(systemName: "arrow.down.circle")
                        }
                        Text(isWorking ? "正在获取…" : "获取并解析")
                    }
                }
                .buttonStyle(KumoPrimaryButtonStyle())
                .disabled(isWorking || subscriptionURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .opacity(isWorking || subscriptionURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.48 : 1)
            }
        }
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(KumoPalette.coral)
                .padding(.top, 1)
            Text(message)
                .font(.system(size: 11.5, weight: .medium, design: .rounded))
                .foregroundStyle(KumoPalette.coral)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(KumoPalette.coral.opacity(0.075)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(KumoPalette.coral.opacity(0.19), lineWidth: 1))
    }

    private func parsePasted() {
        errorText = nil
        result = nil
        let raw = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else {
            errorText = "请先粘贴链接、订阅内容或 IP:端口 列表"
            return
        }
        let parsed = SubscriptionParser.parse(raw, sourceName: "剪贴板")
        if parsed.profiles.isEmpty {
            errorText = parsed.issues.first ?? "没有解析到可用节点"
        } else {
            result = parsed
        }
    }

    private func fetchAndParse() {
        guard !isWorking else { return }
        errorText = nil
        result = nil
        isWorking = true
        Task {
            do {
                let fetched = try await model.fetchSubscription(subscriptionURL)
                let parsed = SubscriptionParser.parse(fetched.text, sourceName: fetched.sourceName)
                isWorking = false
                if parsed.profiles.isEmpty {
                    errorText = parsed.issues.first ?? "订阅中没有解析到可用节点"
                } else {
                    result = parsed
                }
            } catch {
                isWorking = false
                errorText = error.localizedDescription
            }
        }
    }

    private func apply(_ result: SubscriptionImport) {
        let added = model.addProfiles(result.profiles)
        model.modal = nil
        if added == 0 {
            model.showToast("这些节点已经存在", systemImage: "checkmark.circle")
        } else if result.issues.isEmpty {
            model.showToast("已导入 \(added) 个节点", systemImage: "checkmark.circle.fill")
        } else {
            model.showToast("已导入 \(added) 个节点，忽略 \(result.issues.count) 条提示", systemImage: "checkmark.circle.fill")
        }
    }
}

// MARK: - Preview card

private struct ImportPreviewCard: View {
    let result: SubscriptionImport
    let onImport: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .center, spacing: 10) {
                ZStack {
                    Circle().fill(KumoPalette.accent.opacity(0.11))
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundStyle(KumoPalette.accent)
                }
                .frame(width: 30, height: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text("发现 \(result.profiles.count) 个节点")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(KumoPalette.ink)
                    Text("识别为 \(result.format.title)")
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundStyle(KumoPalette.inkTertiary)
                }
                Spacer()
                KumoPillLabel("本地解析", systemImage: "lock.fill", color: KumoPalette.aqua, fontSize: 10)
            }

            if !result.issues.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 9.5, weight: .semibold))
                        Text("\(result.issues.count) 条提示")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(KumoPalette.amber)
                    ForEach(Array(result.issues.prefix(3).enumerated()), id: \.offset) { _, issue in
                        Text("· \(issue)")
                            .font(.system(size: 10.5, weight: .regular, design: .rounded))
                            .foregroundStyle(KumoPalette.inkSecondary)
                            .lineLimit(2)
                    }
                    if result.issues.count > 3 {
                        Text("另有 \(result.issues.count - 3) 条提示未显示")
                            .font(.system(size: 10.5, weight: .regular, design: .rounded))
                            .foregroundStyle(KumoPalette.inkTertiary)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(KumoPalette.amber.opacity(0.055)))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(KumoPalette.amber.opacity(0.14), lineWidth: 1))
            }

            VStack(spacing: 0) {
                ForEach(Array(result.profiles.prefix(4).enumerated()), id: \.element.id) { index, profile in
                    HStack(spacing: 10) {
                        ProtocolTile(profile.proto, size: 30)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(profile.name)
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(KumoPalette.ink)
                                .lineLimit(1)
                            Text(profile.subtitle)
                                .font(.system(size: 10, weight: .regular, design: .rounded))
                                .foregroundStyle(KumoPalette.inkTertiary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 8)
                        Text(profile.proto.title)
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(KumoPalette.tint(for: profile.proto))
                    }
                    .padding(.vertical, 7)
                    if index < min(result.profiles.count, 4) - 1 {
                        KumoRowDivider()
                    }
                }
                if result.profiles.count > 4 {
                    HStack {
                        Text("还有 \(result.profiles.count - 4) 个节点将在导入后显示")
                            .font(.system(size: 10.5, weight: .regular, design: .rounded))
                            .foregroundStyle(KumoPalette.inkTertiary)
                        Spacer()
                    }
                    .padding(.top, 4)
                }
            }

            HStack {
                Text("重复节点会自动跳过")
                    .font(.system(size: 10.5, weight: .regular, design: .rounded))
                    .foregroundStyle(KumoPalette.inkTertiary)
                Spacer()
                Button {
                    onImport()
                } label: {
                    Label("导入 \(result.profiles.count) 个节点", systemImage: "plus")
                }
                .buttonStyle(KumoPrimaryButtonStyle())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .kumoCard(padding: 16, radius: 20, fill: KumoPalette.surfaceRaised.opacity(0.62))
    }
}
