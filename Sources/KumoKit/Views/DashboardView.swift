import SwiftUI

public struct DashboardView: View {
    @ObservedObject var model: AppModel
    @KumoState private var width: CGFloat = 900

    public init(model: AppModel) {
        self.model = model
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PageHeader(
                    eyebrow: "Overview",
                    title: "总览",
                    subtitle: "连接状态、当前节点与实时流量，一屏掌握。"
                ) {
                    DashboardHeaderActions(model: model, showLabels: width > 640)
                }

                if width >= 820 {
                    HStack(alignment: .top, spacing: 16) {
                        ConnectionHero(model: model)
                            .frame(maxWidth: .infinity)
                        DashboardSideColumn(model: model)
                            .frame(width: 318)
                    }
                } else {
                    VStack(spacing: 16) {
                        ConnectionHero(model: model)
                        DashboardSideColumn(model: model)
                    }
                }

                if width >= 760 {
                    HStack(alignment: .top, spacing: 16) {
                        TrafficChartCard(model: model)
                            .frame(maxWidth: .infinity)
                        RecentActivityCard(model: model)
                            .frame(width: 300)
                    }
                } else {
                    VStack(spacing: 16) {
                        TrafficChartCard(model: model)
                        RecentActivityCard(model: model)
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
    }
}

private struct DashboardHeaderActions: View {
    @ObservedObject var model: AppModel
    let showLabels: Bool

    var body: some View {
        HStack(spacing: 8) {
            Button {
                model.openImport()
            } label: {
                if showLabels {
                    Label("导入", systemImage: "square.and.arrow.down")
                } else {
                    Image(systemName: "square.and.arrow.down")
                }
            }
            .buttonStyle(KumoSoftButtonStyle(height: 38))

            Button {
                model.openAddProfile()
            } label: {
                if showLabels {
                    Label("添加节点", systemImage: "plus")
                } else {
                    Image(systemName: "plus")
                }
            }
            .buttonStyle(KumoPrimaryButtonStyle(compact: true))
        }
    }
}

// MARK: - Connection hero

private struct ConnectionHero: View {
    @ObservedObject var model: AppModel

    var body: some View {
        let phase = model.phase
        let connected = phase == .connected

        ZStack {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x121A1A), Color(hex: 0x0B1112)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .fill(KumoPalette.accent.opacity(connected ? 0.15 : 0.045))
                .frame(width: 300, height: 300)
                .blur(radius: 64)
                .offset(x: -180, y: 74)

            Circle()
                .fill(KumoPalette.aqua.opacity(connected ? 0.13 : 0.035))
                .frame(width: 240, height: 240)
                .blur(radius: 70)
                .offset(x: 210, y: -120)

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center) {
                    Eyebrow("Kumo Tunnel", color: KumoPalette.accent.opacity(0.82))
                    Spacer()
                    StatusPill(phase)
                }

                Spacer(minLength: 8)

                HStack(spacing: 18) {
                    PowerOrb(phase: phase) {
                        model.toggleConnection()
                    }

                    VStack(alignment: .leading, spacing: 9) {
                        Text(headline(for: phase))
                            .font(.system(size: 29, weight: .bold, design: .rounded))
                            .tracking(-0.5)
                            .foregroundStyle(KumoPalette.ink)
                            .lineLimit(2)
                            .minimumScaleFactor(0.85)
                        Text(detail(for: phase))
                            .font(.system(size: 12.5, weight: .regular, design: .rounded))
                            .foregroundStyle(KumoPalette.inkSecondary)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 7) {
                            if connected {
                                SessionDurationPill(connectedAt: model.connectedAt)
                            }
                            KumoPillLabel(
                                "\(model.settings.mode.title)模式",
                                systemImage: model.settings.mode.systemImage,
                                color: connected ? KumoPalette.accent : KumoPalette.inkSecondary,
                                filled: true
                            )
                        }
                        .padding(.top, 2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                Spacer(minLength: 8)

                KumoRowDivider()

                HStack(spacing: 0) {
                    HeroMetric(
                        icon: "arrow.down",
                        label: "实时下行",
                        value: connected ? KumoFormat.rate(model.traffic.downloadRate) : "—",
                        tint: KumoPalette.aqua
                    )
                    verticalRule
                    HeroMetric(
                        icon: "arrow.up",
                        label: "实时上行",
                        value: connected ? KumoFormat.rate(model.traffic.uploadRate) : "—",
                        tint: KumoPalette.accent
                    )
                    verticalRule
                    HeroMetric(
                        icon: "chart.bar.fill",
                        label: "本次流量",
                        value: connected
                            ? KumoFormat.bytes(model.traffic.downloadTotal + model.traffic.uploadTotal)
                            : "—",
                        tint: KumoPalette.inkSecondary
                    )
                }
                .padding(.top, 13)
            }
            .padding(24)
        }
        .frame(height: 410)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(
                    connected ? KumoPalette.accent.opacity(0.28) : KumoPalette.hairline,
                    lineWidth: 1
                )
        )
    }

    private var verticalRule: some View {
        Rectangle()
            .fill(KumoPalette.hairline)
            .frame(width: 1, height: 30)
            .padding(.horizontal, 13)
    }

    private func headline(for phase: TunnelPhase) -> String {
        switch phase {
        case .connected: "已安全连接"
        case .connecting: "正在建立隧道"
        case .disconnecting: "正在安全断开"
        case .disconnected: "准备好出发"
        }
    }

    private func detail(for phase: TunnelPhase) -> String {
        switch phase {
        case .connected:
            "所有流量正在通过当前节点转发，轻触圆环即可断开。"
        case .connecting:
            "正在启动 sing-box 核心并安装虚拟网卡，请稍候。"
        case .disconnecting:
            "正在关闭隧道并恢复系统网络。"
        case .disconnected:
            "轻触圆环开始连接。首次连接时 iPad 会请求 VPN 权限。"
        }
    }
}

private struct HeroMetric: View {
    let icon: String
    let label: String
    let value: String
    let tint: Color

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 18, height: 18)
                .background(Circle().fill(tint.opacity(0.11)))
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundStyle(KumoPalette.inkTertiary)
                Text(value)
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(KumoPalette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct PowerOrb: View {
    let phase: TunnelPhase
    let action: () -> Void

    var body: some View {
        let connected = phase == .connected
        let busy = phase.isBusy
        let tint = KumoPalette.tint(for: phase)

        Button(action: action) {
            ZStack {
                if connected {
                    Circle()
                        .fill(KumoPalette.accent.opacity(0.27))
                        .frame(width: 152, height: 152)
                        .blur(radius: 26)
                }

                Circle()
                    .stroke(
                        LinearGradient(
                            colors: connected
                                ? [KumoPalette.accent, KumoPalette.aqua, KumoPalette.accent.opacity(0.25)]
                                : [Color.white.opacity(0.18), Color.white.opacity(0.04)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )
                    .frame(width: 164, height: 164)

                Circle()
                    .fill(
                        connected
                            ? AnyShapeStyle(KumoPalette.signalGradient)
                            : AnyShapeStyle(KumoPalette.surfaceRaised)
                    )
                    .frame(width: 138, height: 138)
                    .overlay(
                        Circle()
                            .strokeBorder(
                                connected ? Color.white.opacity(0.25) : KumoPalette.hairlineStrong,
                                lineWidth: 1
                            )
                    )
                    .shadow(
                        color: connected ? KumoPalette.accent.opacity(0.34) : .clear,
                        radius: 20,
                        x: 0,
                        y: 10
                    )

                if busy {
                    RotatingArc(color: KumoPalette.amber)
                        .frame(width: 164, height: 164)
                }

                Image(systemName: "power")
                    .font(.system(size: 42, weight: .semibold))
                    .foregroundStyle(connected ? KumoPalette.accentInk : tint.opacity(connected ? 1 : 0.82))
            }
            .frame(width: 170, height: 170)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(connected ? "断开连接" : "开始连接")
        .accessibilityHint("切换 Kumo VPN 隧道")
    }
}

private struct RotatingArc: View {
    let color: Color

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
            let angle = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2) * 180
            Circle()
                .trim(from: 0.02, to: 0.24)
                .stroke(
                    color,
                    style: StrokeStyle(lineWidth: 3, lineCap: .round)
                )
                .rotationEffect(.degrees(angle))
        }
    }
}

private struct SessionDurationPill: View {
    let connectedAt: Date?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            HStack(spacing: 5) {
                Image(systemName: "timer")
                    .font(.system(size: 10, weight: .semibold))
                Text(KumoFormat.duration(context.date.timeIntervalSince(connectedAt ?? context.date)))
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
            }
            .foregroundStyle(KumoPalette.inkSecondary)
            .padding(.horizontal, 9)
            .frame(height: 25)
            .background(Capsule().fill(Color.white.opacity(0.045)))
            .overlay(Capsule().strokeBorder(KumoPalette.hairline, lineWidth: 1))
        }
    }
}

// MARK: - Side column

private struct DashboardSideColumn: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 12) {
            CurrentNodeCard(model: model)
                .frame(height: 144)
            ModeCard(model: model)
                .frame(height: 158)
            SessionCard(model: model)
                .frame(height: 68)
        }
    }
}

private struct CurrentNodeCard: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Button {
            model.route = .nodes
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Eyebrow("当前节点")
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(KumoPalette.inkTertiary)
                }

                Spacer(minLength: 8)

                if let profile = model.currentDisplayProfile {
                    HStack(spacing: 11) {
                        ProtocolTile(profile.proto, size: 42)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(profile.name)
                                .font(.system(size: 15.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(KumoPalette.ink)
                                .lineLimit(1)
                            Text(profile.subtitle)
                                .font(.system(size: 11, weight: .regular, design: .rounded))
                                .foregroundStyle(KumoPalette.inkSecondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }

                    Spacer(minLength: 6)

                    HStack(spacing: 8) {
                        LatencyBadge(
                            milliseconds: model.latencyByProfile[profile.id],
                            pinging: model.pingingProfiles.contains(profile.id)
                        )
                        Spacer(minLength: 4)
                        Text(profile.displayAddress)
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(KumoPalette.inkTertiary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                } else {
                    HStack(spacing: 11) {
                        ProtocolTile(.socks5, size: 42)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("还没有节点")
                                .font(.system(size: 15.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(KumoPalette.ink)
                            Text("添加一个 Miya IP 或导入订阅")
                                .font(.system(size: 11, weight: .regular, design: .rounded))
                                .foregroundStyle(KumoPalette.inkSecondary)
                        }
                        Spacer(minLength: 0)
                    }
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .kumoCard(
            padding: 17,
            radius: 24,
            fill: KumoPalette.surface,
            stroke: model.isConnected ? KumoPalette.accent.opacity(0.22) : KumoPalette.hairline
        )
    }
}

private struct ModeCard: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Eyebrow("分流模式")
                Spacer()
                if model.isConnected {
                    Text("即时生效")
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundStyle(KumoPalette.inkTertiary)
                }
            }

            Spacer(minLength: 7)

            HStack(spacing: 6) {
                ForEach(ProxyMode.allCases) { mode in
                    ModeMiniButton(
                        mode: mode,
                        selected: model.settings.mode == mode
                    ) {
                        model.setMode(mode)
                    }
                }
            }

            Spacer(minLength: 7)

            Text(model.settings.mode.detail)
                .font(.system(size: 11, weight: .regular, design: .rounded))
                .foregroundStyle(KumoPalette.inkTertiary)
                .lineLimit(2)
                .minimumScaleFactor(0.86)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .kumoCard(padding: 17, radius: 24)
    }
}

private struct ModeMiniButton: View {
    let mode: ProxyMode
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: mode.systemImage)
                    .font(.system(size: 12, weight: .semibold))
                Text(mode.title)
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(selected ? KumoPalette.accent : KumoPalette.inkSecondary)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(selected ? KumoPalette.accent.opacity(0.11) : KumoPalette.surfaceRaised)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(selected ? KumoPalette.accent.opacity(0.5) : KumoPalette.hairline, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(mode.title)模式")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct SessionCard: View {
    @ObservedObject var model: AppModel

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(KumoPalette.aqua.opacity(0.10))
                Image(systemName: "timer")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(KumoPalette.aqua)
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 1) {
                Text("本次会话")
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundStyle(KumoPalette.inkTertiary)
                SessionDurationText(connectedAt: model.isConnected ? model.connectedAt : nil)
            }

            Spacer(minLength: 4)

            KumoPillLabel("TUN", systemImage: "network", color: KumoPalette.aqua, fontSize: 10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .kumoCard(padding: 15, radius: 21)
    }
}

private struct SessionDurationText: View {
    let connectedAt: Date?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            Text(connectedAt.map { KumoFormat.duration(context.date.timeIntervalSince($0)) } ?? "--:--:--")
                .font(.system(size: 14, weight: .semibold, design: .monospaced))
                .foregroundStyle(connectedAt == nil ? KumoPalette.inkTertiary : KumoPalette.ink)
        }
    }
}

// MARK: - Lower row

private struct TrafficChartCard: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Eyebrow("Traffic")
                    Text("实时流量")
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(KumoPalette.ink)
                }
                Spacer()
                HStack(spacing: 12) {
                    legend(color: KumoPalette.aqua, text: "下行")
                    legend(color: KumoPalette.accent, text: "上行")
                }
                .padding(.top, 5)
            }

            TrafficAreaChart(
                download: model.traffic.downloadHistory,
                upload: model.traffic.uploadHistory,
                active: model.isConnected
            )
            .frame(height: 118)

            HStack(spacing: 18) {
                totalLabel(icon: "arrow.down", color: KumoPalette.aqua, label: "累计下行",
                           value: KumoFormat.bytes(model.traffic.downloadTotal))
                totalLabel(icon: "arrow.up", color: KumoPalette.accent, label: "累计上行",
                           value: KumoFormat.bytes(model.traffic.uploadTotal))
                Spacer(minLength: 0)
                Text("最近 44 个采样")
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(KumoPalette.inkTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .kumoCard(padding: 20, radius: 24)
    }

    private func legend(color: Color, text: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(text)
                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                .foregroundStyle(KumoPalette.inkSecondary)
        }
    }

    private func totalLabel(icon: String, color: Color, label: String, value: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(color)
            Text(label)
                .font(.system(size: 10.5, weight: .regular, design: .rounded))
                .foregroundStyle(KumoPalette.inkTertiary)
            Text(value)
                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(KumoPalette.inkSecondary)
        }
    }
}

private struct TrafficAreaChart: View {
    let download: [Double]
    let upload: [Double]
    let active: Bool

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Canvas { context, size in
                    // Quiet horizontal guides.
                    for fraction in [0.25, 0.5, 0.75] {
                        var grid = Path()
                        let y = size.height * fraction
                        grid.move(to: CGPoint(x: 0, y: y))
                        grid.addLine(to: CGPoint(x: size.width, y: y))
                        context.stroke(
                            grid,
                            with: .color(Color.white.opacity(0.055)),
                            style: StrokeStyle(lineWidth: 1, dash: [3, 5])
                        )
                    }

                    guard !download.isEmpty, !upload.isEmpty else { return }
                    let maximum = max(download.max() ?? 0, upload.max() ?? 0, 1)
                    let top: CGFloat = 6
                    let bottom = size.height - 2
                    let count = max(download.count, upload.count)
                    guard count > 1 else { return }

                    func points(for values: [Double]) -> [CGPoint] {
                        guard !values.isEmpty else { return [] }
                        return values.enumerated().map { index, value in
                            let x = size.width * CGFloat(index) / CGFloat(max(values.count - 1, 1))
                            let normalized = CGFloat(max(0, value) / maximum)
                            let y = bottom - (bottom - top) * normalized
                            return CGPoint(x: x, y: y)
                        }
                    }

                    let downPoints = points(for: download)
                    if downPoints.count > 1 {
                        var area = Path()
                        area.move(to: CGPoint(x: downPoints[0].x, y: bottom))
                        for point in downPoints { area.addLine(to: point) }
                        area.addLine(to: CGPoint(x: downPoints[downPoints.count - 1].x, y: bottom))
                        area.closeSubpath()
                        context.fill(
                            area,
                            with: .linearGradient(
                                Gradient(colors: [
                                    KumoPalette.aqua.opacity(active ? 0.26 : 0.06),
                                    KumoPalette.aqua.opacity(0.0),
                                ]),
                                startPoint: CGPoint(x: 0, y: 0),
                                endPoint: CGPoint(x: 0, y: size.height)
                            )
                        )

                        var line = Path()
                        line.move(to: downPoints[0])
                        for point in downPoints.dropFirst() { line.addLine(to: point) }
                        context.stroke(
                            line,
                            with: .color(KumoPalette.aqua.opacity(active ? 0.95 : 0.28)),
                            style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
                        )
                    }

                    let upPoints = points(for: upload)
                    if upPoints.count > 1 {
                        var line = Path()
                        line.move(to: upPoints[0])
                        for point in upPoints.dropFirst() { line.addLine(to: point) }
                        context.stroke(
                            line,
                            with: .color(KumoPalette.accent.opacity(active ? 0.82 : 0.2)),
                            style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round)
                        )
                    }
                }

                if !active {
                    VStack(spacing: 6) {
                        Image(systemName: "waveform.path.ecg")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(KumoPalette.inkTertiary)
                        Text("连接后显示实时流量")
                            .font(.system(size: 11.5, weight: .medium, design: .rounded))
                            .foregroundStyle(KumoPalette.inkTertiary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }
}

private struct RecentActivityCard: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 5) {
                    Eyebrow("Recent log")
                    Text("最近活动")
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(KumoPalette.ink)
                }
                Spacer()
                Button {
                    model.route = .logs
                } label: {
                    HStack(spacing: 3) {
                        Text("全部")
                        Image(systemName: "chevron.right")
                            .font(.system(size: 8, weight: .bold))
                    }
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(KumoPalette.inkSecondary)
                }
                .buttonStyle(.plain)
            }

            let recent = Array(model.logs.suffix(4))
            if recent.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "text.alignleft")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(KumoPalette.inkTertiary)
                    Text("连接后查看核心动态")
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                        .foregroundStyle(KumoPalette.inkTertiary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(recent) { entry in
                        HStack(alignment: .top, spacing: 8) {
                            Circle()
                                .fill(KumoPalette.tint(for: entry.level))
                                .frame(width: 5, height: 5)
                                .padding(.top, 5)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.message)
                                    .font(.system(size: 11, weight: .regular, design: .monospaced))
                                    .foregroundStyle(KumoPalette.inkSecondary)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                Text(KumoFormat.clock(entry.date))
                                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                    .foregroundStyle(KumoPalette.inkTertiary)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .kumoCard(padding: 20, radius: 24)
    }
}
