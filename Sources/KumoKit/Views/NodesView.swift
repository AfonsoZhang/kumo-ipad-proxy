import SwiftUI

public struct NodesView: View {
    @ObservedObject var model: AppModel
    @KumoState private var filter: ProxyProtocol?
    @KumoState private var query = ""
    @KumoState private var width: CGFloat = 900
    @KumoState private var pendingDelete: ProxyProfile?

    public init(model: AppModel) {
        self.model = model
    }

    private var filteredProfiles: [ProxyProfile] {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return model.profiles.filter { profile in
            if let filter, profile.proto != filter { return false }
            if search.isEmpty { return true }
            return profile.name.lowercased().contains(search)
                || profile.host.lowercased().contains(search)
                || profile.proto.title.lowercased().contains(search)
        }
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                PageHeader(
                    eyebrow: "Profiles",
                    title: "节点",
                    subtitle: "配置代理入口，选择当前要使用的节点。支持 Miya IP 等 SOCKS5、HTTP 与主流加密协议。"
                ) {
                    HStack(spacing: 8) {
                        Button {
                            model.openImport()
                        } label: {
                            if width > 560 {
                                Label("导入", systemImage: "square.and.arrow.down")
                            } else {
                                Image(systemName: "square.and.arrow.down")
                            }
                        }
                        .buttonStyle(KumoSoftButtonStyle())

                        Button {
                            model.openAddProfile()
                        } label: {
                            if width > 560 {
                                Label("添加节点", systemImage: "plus")
                            } else {
                                Image(systemName: "plus")
                            }
                        }
                        .buttonStyle(KumoPrimaryButtonStyle(compact: true))
                    }
                }

                if model.phase != .disconnected, !model.profiles.isEmpty {
                    connectedBanner
                }

                if model.profiles.isEmpty {
                    emptyState
                } else {
                    filterBar
                    if filteredProfiles.isEmpty {
                        noResultsState
                    } else if width >= 760 {
                        HStack(alignment: .top, spacing: 16) {
                            nodesList
                            inspector
                                .frame(width: 286)
                        }
                    } else {
                        nodesList
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 28)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(WidthReader { width = $0 })
        }
        .scrollIndicators(.hidden)
        .alert(
            "删除这个节点？",
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            )
        ) {
            Button("取消", role: .cancel) { pendingDelete = nil }
            Button("删除", role: .destructive) {
                if let pendingDelete {
                    model.deleteProfile(pendingDelete.id)
                }
                pendingDelete = nil
            }
        } message: {
            Text("会从本机移除「\(pendingDelete?.name ?? "")」。这不会取消服务商处的订阅或套餐。")
        }
    }

    private var connectedBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "lock.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(KumoPalette.amber)
            Text("连接中不能切换节点。断开后即可更换并重连。")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(KumoPalette.inkSecondary)
            Spacer(minLength: 10)
            Button("断开连接") {
                model.disconnect()
            }
            .buttonStyle(KumoSoftButtonStyle(
                foreground: KumoPalette.amber,
                background: KumoPalette.amber.opacity(0.10),
                stroke: KumoPalette.amber.opacity(0.24),
                height: 31,
                horizontal: 12
            ))
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 46)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(KumoPalette.amber.opacity(0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(KumoPalette.amber.opacity(0.18), lineWidth: 1)
        )
    }

    private var filterBar: some View {
        HStack(spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    KumoFilterChip("全部", count: model.profiles.count, selected: filter == nil) {
                        filter = nil
                    }
                    ForEach(ProxyProtocol.allCases) { proto in
                        let count = model.profiles.filter { $0.proto == proto }.count
                        if count > 0 {
                            KumoFilterChip(proto.title, count: count, selected: filter == proto) {
                                filter = proto
                            }
                        }
                    }
                }
            }
            KumoSearchField("搜索名称或地址", text: $query, width: width > 700 ? 210 : 154)
        }
    }

    private var nodesList: some View {
        LazyVStack(spacing: 9) {
            ForEach(filteredProfiles) { profile in
                NodeRow(
                    profile: profile,
                    isSelected: model.selectedProfileID == profile.id,
                    isActive: model.isConnected && model.activeProfileID == profile.id,
                    latency: model.latencyByProfile[profile.id],
                    isPinging: model.pingingProfiles.contains(profile.id),
                    canSwitch: model.phase.canSwitchProfile,
                    onSelect: { model.selectProfile(profile.id) },
                    onPing: { model.ping(profile) },
                    onEdit: { model.modal = .editProfile(profile.id) },
                    onDelete: {
                        if model.phase != .disconnected, model.activeProfileID == profile.id {
                            model.showToast("请先断开当前连接，再删除正在使用的节点", systemImage: "lock.fill")
                        } else {
                            pendingDelete = profile
                        }
                    }
                )
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var inspector: some View {
        if let profile = model.selectedProfile {
            NodeInspectorCard(
                model: model,
                profile: profile,
                onPing: { model.ping(profile) },
                onEdit: { model.modal = .editProfile(profile.id) },
                onDelete: { pendingDelete = profile }
            )
        }
    }

    private var emptyState: some View {
        VStack(spacing: 0) {
            BrandMark(size: 58)
                .padding(.top, 6)
            Text("从一个 IP 开始")
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundStyle(KumoPalette.ink)
                .padding(.top, 16)
            Text("添加 Miya IP 或任意 SOCKS5 节点。也可以导入 Clash / v2rayN 分享链接、Base64 订阅或一份 YAML 配置。")
                .font(.system(size: 13, weight: .regular, design: .rounded))
                .foregroundStyle(KumoPalette.inkSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 450)
                .padding(.top, 8)
            HStack(spacing: 9) {
                Button {
                    model.openMiyaProfile()
                } label: {
                    Label("添加 Miya IP", systemImage: "plus")
                }
                .buttonStyle(KumoPrimaryButtonStyle())

                Button {
                    model.openImport()
                } label: {
                    Label("导入链接或订阅", systemImage: "square.and.arrow.down")
                }
                .buttonStyle(KumoSoftButtonStyle())

                Button("手动添加") {
                    model.openAddProfile()
                }
                .buttonStyle(.plain)
                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                .foregroundStyle(KumoPalette.inkSecondary)
                .padding(.horizontal, 6)
            }
            .padding(.top, 20)

            HStack(spacing: 16) {
                tip(icon: "number", text: "SOCKS5 · IP + 端口")
                tip(icon: "person.badge.key", text: "用户名 / 密码")
                tip(icon: "link", text: "分享链接 / 订阅")
            }
            .padding(.top, 22)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 46)
        .padding(.horizontal, 24)
        .kumoCard(radius: 28)
    }

    private func tip(icon: String, text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(KumoPalette.accent.opacity(0.8))
            Text(text)
                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                .foregroundStyle(KumoPalette.inkTertiary)
        }
    }

    private var noResultsState: some View {
        VStack(spacing: 14) {
            EmptyStatePanel(
                icon: "line.3.horizontal.decrease.circle",
                title: "没有匹配的节点",
                detail: "换一个关键词，或清除当前筛选查看全部节点。"
            )
            Button("清除筛选") {
                filter = nil
                query = ""
            }
            .buttonStyle(KumoSoftButtonStyle())
            .padding(.bottom, 28)
        }
        .frame(maxWidth: .infinity)
        .kumoCard(radius: 24)
    }
}

// MARK: - Node row

private struct NodeRow: View {
    let profile: ProxyProfile
    let isSelected: Bool
    let isActive: Bool
    let latency: Int?
    let isPinging: Bool
    let canSwitch: Bool
    let onSelect: () -> Void
    let onPing: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onSelect) {
                HStack(spacing: 12) {
                    ProtocolTile(profile.proto, size: 42)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 7) {
                            Text(profile.name)
                                .font(.system(size: 14.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(KumoPalette.ink)
                                .lineLimit(1)
                            if isActive {
                                Text("已连接")
                                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(KumoPalette.accent)
                                    .padding(.horizontal, 6)
                                    .frame(height: 18)
                                    .background(Capsule().fill(KumoPalette.accent.opacity(0.12)))
                            }
                        }
                        Text(profile.subtitle)
                            .font(.system(size: 11.5, weight: .regular, design: .rounded))
                            .foregroundStyle(KumoPalette.inkSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer(minLength: 6)
                    LatencyBadge(milliseconds: latency, pinging: isPinging)
                    ZStack {
                        Circle()
                            .fill(isSelected ? KumoPalette.accent : Color.clear)
                        Circle()
                            .strokeBorder(
                                isSelected ? KumoPalette.accent : KumoPalette.hairlineStrong,
                                lineWidth: 1.2
                            )
                        if isSelected {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .heavy))
                                .foregroundStyle(KumoPalette.accentInk)
                        }
                    }
                    .frame(width: 22, height: 22)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(profile.name)，\(profile.subtitle)")
            .accessibilityHint(canSwitch ? "设为当前节点" : "请先断开连接再切换节点")

            Menu {
                Button {
                    onPing()
                } label: {
                    Label("测试 TCP 延迟", systemImage: "bolt.fill")
                }
                Button {
                    onEdit()
                } label: {
                    Label("编辑节点", systemImage: "pencil")
                }
                Divider()
                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Label("删除节点", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(KumoPalette.inkTertiary)
                    .frame(width: 28, height: 34)
                    .contentShape(Rectangle())
            }
            .kumoMenuStyle()
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("更多操作")
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(isSelected ? KumoPalette.surfaceRaised : KumoPalette.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(
                    isSelected ? KumoPalette.accent.opacity(0.36) : KumoPalette.hairline,
                    lineWidth: 1
                )
        )
    }
}

// MARK: - Inspector

private struct NodeInspectorCard: View {
    @ObservedObject var model: AppModel
    let profile: ProxyProfile
    let onPing: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Eyebrow("Node inspector")
                Spacer()
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(KumoPalette.inkTertiary)
            }

            HStack(spacing: 12) {
                ProtocolTile(profile.proto, size: 46)
                VStack(alignment: .leading, spacing: 3) {
                    Text(profile.name)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(KumoPalette.ink)
                        .lineLimit(2)
                    Text(profile.source.isEmpty ? "手动配置" : "来自 \(profile.source)")
                        .font(.system(size: 10.5, weight: .regular, design: .rounded))
                        .foregroundStyle(KumoPalette.inkTertiary)
                }
            }
            .padding(.top, 14)

            HStack(spacing: 7) {
                LatencyBadge(
                    milliseconds: model.latencyByProfile[profile.id],
                    pinging: model.pingingProfiles.contains(profile.id)
                )
                Text("TCP 端口可达性")
                    .font(.system(size: 10.5, weight: .regular, design: .rounded))
                    .foregroundStyle(KumoPalette.inkTertiary)
            }
            .padding(.top, 12)

            KumoRowDivider()
                .padding(.vertical, 14)

            VStack(spacing: 9) {
                detailRow("服务器", profile.host, monospaced: true)
                detailRow("端口", String(profile.port), monospaced: true)
                detailRow("协议", profile.proto.title)
                if profile.proto.usesTransport {
                    detailRow("传输", transportSummary)
                    detailRow("加密", tlsSummary)
                } else if profile.effectiveTLS {
                    detailRow("加密", tlsSummary)
                }
                if !profile.username.isEmpty {
                    detailRow("用户名", profile.username, monospaced: true)
                }
                if hasCredential {
                    detailRow("凭据", "已填写")
                }
                if !profile.realityShortID.isEmpty {
                    detailRow("Short ID", profile.realityShortID, monospaced: true)
                }
            }

            KumoRowDivider()
                .padding(.vertical, 14)

            Button(action: onPing) {
                Label("测试 TCP 延迟", systemImage: "bolt.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(KumoSoftButtonStyle(
                foreground: KumoPalette.accent,
                background: KumoPalette.accent.opacity(0.10),
                stroke: KumoPalette.accent.opacity(0.23)
            ))
            .disabled(model.pingingProfiles.contains(profile.id))

            HStack(spacing: 8) {
                Button(action: onEdit) {
                    Label("编辑", systemImage: "pencil")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(KumoSoftButtonStyle(height: 36))

                Button(action: onDelete) {
                    Label("删除", systemImage: "trash")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(KumoSoftButtonStyle(
                    foreground: KumoPalette.coral,
                    background: KumoPalette.coral.opacity(0.075),
                    stroke: KumoPalette.coral.opacity(0.18),
                    height: 36
                ))
            }
            .padding(.top, 8)

            Text("凭据仅保存在本机。TCP 延迟只代表端口可达，不代表代理一定可用。")
                .font(.system(size: 10.5, weight: .regular, design: .rounded))
                .foregroundStyle(KumoPalette.inkTertiary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .kumoCard(padding: 17, radius: 24)
    }

    private var transportSummary: String {
        switch profile.transport {
        case .tcp: "TCP"
        case .ws: "WebSocket"
        case .grpc: "gRPC"
        case .http: "HTTP/2"
        }
    }

    private var tlsSummary: String {
        if profile.reality { return "REALITY" }
        return profile.effectiveTLS ? "TLS" : "关闭"
    }

    private var hasCredential: Bool {
        !profile.password.isEmpty || !profile.uuid.isEmpty
    }

    private func detailRow(_ label: String, _ value: String, monospaced: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label)
                .font(.system(size: 11, weight: .regular, design: .rounded))
                .foregroundStyle(KumoPalette.inkTertiary)
                .frame(width: 58, alignment: .leading)
            Text(value)
                .font(.system(size: 11.5, weight: .medium, design: monospaced ? .monospaced : .rounded))
                .foregroundStyle(KumoPalette.inkSecondary)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 0)
        }
    }
}
