import SwiftUI

private enum LogFilterOption: String, CaseIterable, Identifiable {
    case all
    case error
    case warn
    case info
    case debug

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: "全部"
        case .error: "错误"
        case .warn: "警告"
        case .info: "信息"
        case .debug: "调试"
        }
    }

    func includes(_ entry: LogEntry) -> Bool {
        switch self {
        case .all: true
        case .error: entry.level == .error
        case .warn: entry.level == .warn
        case .info: entry.level == .info
        case .debug: entry.level == .debug || entry.level == .trace
        }
    }
}

public struct LogsView: View {
    @ObservedObject var model: AppModel
    @KumoState private var filter: LogFilterOption = .all

    public init(model: AppModel) {
        self.model = model
    }

    private var filteredLogs: [LogEntry] {
        model.logs.filter { filter.includes($0) }
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                PageHeader(
                    eyebrow: "Core logs",
                    title: "日志",
                    subtitle: "查看 sing-box 核心的实时活动，快速定位 DNS、路由与出站连接问题。"
                ) {
                    Button {
                        model.clearLogs()
                    } label: {
                        Label("清空", systemImage: "trash")
                    }
                    .buttonStyle(KumoSoftButtonStyle(
                        foreground: model.logs.isEmpty ? KumoPalette.inkTertiary : KumoPalette.inkSecondary
                    ))
                    .disabled(model.logs.isEmpty)
                }

                filterBar
                console
            }
            .padding(.horizontal, 28)
            .padding(.top, 28)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
    }

    private var filterBar: some View {
        HStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(LogFilterOption.allCases) { option in
                        let count = model.logs.filter { option.includes($0) }.count
                        KumoFilterChip(option.title, count: option == .all ? count : nil, selected: filter == option) {
                            filter = option
                        }
                    }
                }
            }
            Spacer(minLength: 4)
            KumoPillLabel(
                model.isConnected ? "实时流" : "未连接",
                systemImage: model.isConnected ? "dot.radiowaves.left.and.right" : "pause.fill",
                color: model.isConnected ? KumoPalette.aqua : KumoPalette.inkSecondary,
                fontSize: 10
            )
        }
    }

    private var console: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                HStack(spacing: 5) {
                    Circle().fill(KumoPalette.coral.opacity(0.82)).frame(width: 8, height: 8)
                    Circle().fill(KumoPalette.amber.opacity(0.82)).frame(width: 8, height: 8)
                    Circle().fill(KumoPalette.accent.opacity(0.82)).frame(width: 8, height: 8)
                }
                Text("sing-box")
                    .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(KumoPalette.inkSecondary)
                Text(SingBoxConfigBuilder.engineVersion)
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(KumoPalette.inkTertiary)
                Spacer()
                Text("\(filteredLogs.count) 条")
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(KumoPalette.inkTertiary)
                StatusPill(model.phase)
            }
            .padding(.horizontal, 18)
            .frame(height: 50)

            KumoRowDivider()

            ScrollViewReader { proxy in
                ScrollView {
                    if filteredLogs.isEmpty {
                        EmptyStatePanel(
                            icon: model.logs.isEmpty ? "terminal" : "line.3.horizontal.decrease.circle",
                            title: model.logs.isEmpty ? "暂无日志" : "当前筛选下没有日志",
                            detail: model.logs.isEmpty
                                ? "连接后，sing-box 核心的活动会显示在这里。"
                                : "换一个级别查看其他核心日志。"
                        )
                        .frame(maxWidth: .infinity, minHeight: 390)
                    } else {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(filteredLogs) { entry in
                                LogRow(entry: entry)
                            }
                            Color.clear
                                .frame(height: 1)
                                .id("kumo-log-bottom")
                        }
                        .padding(.vertical, 8)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onAppear {
                    scrollToBottom(proxy, animated: false)
                }
                .onChange(of: model.logs.count) { _, _ in
                    scrollToBottom(proxy, animated: true)
                }
                .onChange(of: filter) { _, _ in
                    scrollToBottom(proxy, animated: false)
                }
            }
        }
        .frame(height: 552)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(hex: 0x0A1011))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(KumoPalette.hairline, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy, animated: Bool) {
        DispatchQueue.main.async {
            if animated {
                withAnimation(.easeOut(duration: 0.16)) {
                    proxy.scrollTo("kumo-log-bottom", anchor: .bottom)
                }
            } else {
                proxy.scrollTo("kumo-log-bottom", anchor: .bottom)
            }
        }
    }
}

private struct LogRow: View {
    let entry: LogEntry

    var body: some View {
        let tint = KumoPalette.tint(for: entry.level)
        HStack(alignment: .top, spacing: 10) {
            Text(KumoFormat.clock(entry.date))
                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                .foregroundStyle(KumoPalette.inkTertiary)
                .frame(width: 60, alignment: .leading)
                .padding(.top, 2)
            Text(entry.level.title)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .tracking(0.4)
                .foregroundStyle(tint)
                .frame(width: 42, alignment: .leading)
                .padding(.top, 2)
            Circle()
                .fill(tint.opacity(entry.level == .info ? 0.8 : 0.55))
                .frame(width: 4, height: 4)
                .padding(.top, 6)
            Text(entry.message)
                .font(.system(size: 11.5, weight: .regular, design: .monospaced))
                .foregroundStyle(messageColor)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
    }

    private var messageColor: Color {
        switch entry.level {
        case .error: KumoPalette.coral.opacity(0.92)
        case .warn: KumoPalette.amber.opacity(0.9)
        case .info: KumoPalette.ink.opacity(0.82)
        case .debug, .trace: KumoPalette.inkSecondary
        }
    }
}
