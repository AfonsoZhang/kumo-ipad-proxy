import SwiftUI

// MARK: - Brand

public struct BrandMark: View {
    let size: CGFloat

    public init(size: CGFloat = 40) {
        self.size = size
    }

    public var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x1C2924), Color(hex: 0x0A100D)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                .strokeBorder(Color.white.opacity(0.13), lineWidth: 1)
            Image(systemName: "wind")
                .font(.system(size: size * 0.43, weight: .heavy))
                .foregroundStyle(KumoPalette.signalGradient)
        }
        .frame(width: size, height: size)
        .shadow(color: KumoPalette.accent.opacity(0.14), radius: size * 0.3, x: 0, y: size * 0.12)
        .accessibilityHidden(true)
    }
}

public struct Eyebrow: View {
    let text: String
    var color: Color = KumoPalette.inkTertiary

    public init(_ text: String, color: Color = KumoPalette.inkTertiary) {
        self.text = text
        self.color = color
    }

    public var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
            .tracking(1.55)
            .foregroundStyle(color)
            .lineLimit(1)
    }
}

// MARK: - Page header

public struct PageHeader<Trailing: View>: View {
    let eyebrow: String
    let title: String
    let subtitle: String
    let trailing: Trailing

    public init(
        eyebrow: String,
        title: String,
        subtitle: String,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.eyebrow = eyebrow
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 18) {
            VStack(alignment: .leading, spacing: 7) {
                Eyebrow(eyebrow, color: KumoPalette.accent.opacity(0.82))
                Text(title)
                    .font(.system(size: 31, weight: .bold, design: .rounded))
                    .tracking(-0.6)
                    .foregroundStyle(KumoPalette.ink)
                Text(subtitle)
                    .font(.system(size: 13.5, weight: .regular, design: .rounded))
                    .foregroundStyle(KumoPalette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(2)
            }
            Spacer(minLength: 12)
            trailing
                .padding(.top, 3)
        }
    }
}

public extension PageHeader where Trailing == EmptyView {
    init(eyebrow: String, title: String, subtitle: String) {
        self.init(eyebrow: eyebrow, title: title, subtitle: subtitle) { EmptyView() }
    }
}

// MARK: - Buttons

public struct KumoPrimaryButtonStyle: ButtonStyle {
    var compact = false

    public init(compact: Bool = false) {
        self.compact = compact
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 12.5 : 13.5, weight: .semibold, design: .rounded))
            .foregroundStyle(KumoPalette.accentInk)
            .padding(.horizontal, compact ? 13 : 16)
            .frame(height: compact ? 34 : 40)
            .background(
                Capsule(style: .continuous)
                    .fill(KumoPalette.accent)
                    .opacity(configuration.isPressed ? 0.78 : 1)
            )
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

public struct KumoSoftButtonStyle: ButtonStyle {
    var foreground: Color
    var background: Color
    var stroke: Color
    var height: CGFloat
    var horizontal: CGFloat

    public init(
        foreground: Color = KumoPalette.ink,
        background: Color = KumoPalette.surfaceRaised,
        stroke: Color = KumoPalette.hairlineStrong,
        height: CGFloat = 38,
        horizontal: CGFloat = 14
    ) {
        self.foreground = foreground
        self.background = background
        self.stroke = stroke
        self.height = height
        self.horizontal = horizontal
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .foregroundStyle(foreground)
            .padding(.horizontal, horizontal)
            .frame(height: height)
            .background(
                Capsule(style: .continuous)
                    .fill(background.opacity(configuration.isPressed ? 0.72 : 1))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(stroke, lineWidth: 1)
                    .opacity(configuration.isPressed ? 0.5 : 1)
            )
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

public struct KumoIconButtonStyle: ButtonStyle {
    var size: CGFloat
    var foreground: Color
    var background: Color

    public init(
        size: CGFloat = 34,
        foreground: Color = KumoPalette.inkSecondary,
        background: Color = KumoPalette.surfaceRaised
    ) {
        self.size = size
        self.foreground = foreground
        self.background = background
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(foreground)
            .frame(width: size, height: size)
            .background(Circle().fill(background.opacity(configuration.isPressed ? 0.68 : 1)))
            .overlay(Circle().strokeBorder(KumoPalette.hairline, lineWidth: 1))
            .contentShape(Circle())
            .scaleEffect(configuration.isPressed ? 0.93 : 1)
    }
}

// MARK: - Small labels

public struct KumoPillLabel: View {
    let text: String
    var systemImage: String?
    var color: Color
    var filled: Bool
    var fontSize: CGFloat

    public init(
        _ text: String,
        systemImage: String? = nil,
        color: Color = KumoPalette.accent,
        filled: Bool = true,
        fontSize: CGFloat = 11
    ) {
        self.text = text
        self.systemImage = systemImage
        self.color = color
        self.filled = filled
        self.fontSize = fontSize
    }

    public var body: some View {
        HStack(spacing: 5) {
            if let systemImage {
                Image(systemName: systemImage).font(.system(size: fontSize - 1, weight: .semibold))
            }
            Text(text)
                .font(.system(size: fontSize, weight: .semibold, design: .rounded))
                .lineLimit(1)
        }
        .foregroundStyle(filled ? color : color.opacity(0.88))
        .padding(.horizontal, 9)
        .frame(height: 25)
        .background(
            Capsule(style: .continuous)
                .fill(color.opacity(filled ? 0.13 : 0.06))
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(color.opacity(filled ? 0.22 : 0.15), lineWidth: 1)
        )
    }
}

public struct StatusPill: View {
    let phase: TunnelPhase

    public init(_ phase: TunnelPhase) {
        self.phase = phase
    }

    public var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(KumoPalette.tint(for: phase))
                .frame(width: 6, height: 6)
                .shadow(color: KumoPalette.tint(for: phase).opacity(phase == .connected ? 0.9 : 0), radius: 5)
            Text(phase.title)
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .foregroundStyle(KumoPalette.tint(for: phase))
        }
        .padding(.horizontal, 11)
        .frame(height: 28)
        .background(Capsule().fill(KumoPalette.tint(for: phase).opacity(0.11)))
        .overlay(Capsule().strokeBorder(KumoPalette.tint(for: phase).opacity(0.22), lineWidth: 1))
    }
}

public struct ProtocolTile: View {
    let proto: ProxyProtocol
    var size: CGFloat = 42

    public init(_ proto: ProxyProtocol, size: CGFloat = 42) {
        self.proto = proto
        self.size = size
    }

    public var body: some View {
        let tint = KumoPalette.tint(for: proto)
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.31, style: .continuous)
                .fill(tint.opacity(0.12))
            RoundedRectangle(cornerRadius: size * 0.31, style: .continuous)
                .strokeBorder(tint.opacity(0.26), lineWidth: 1)
            Text(proto.shortCode)
                .font(.system(size: size * 0.31, weight: .heavy, design: .rounded))
                .foregroundStyle(tint)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

public struct LatencyBadge: View {
    let milliseconds: Int?
    var pinging = false
    var prefix = "TCP"

    public init(milliseconds: Int?, pinging: Bool = false, prefix: String = "TCP") {
        self.milliseconds = milliseconds
        self.pinging = pinging
        self.prefix = prefix
    }

    public var body: some View {
        let tint = KumoPalette.latencyTint(milliseconds)
        HStack(spacing: 5) {
            if pinging {
                ProgressView()
                    .controlSize(.mini)
                    .tint(tint)
                Text("测速中")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(KumoPalette.inkSecondary)
            } else {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(tint)
                Text(milliseconds == nil ? "-- ms" : "\(milliseconds ?? 0) ms")
                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(tint)
            }
        }
        .padding(.horizontal, 9)
        .frame(height: 25)
        .background(Capsule().fill(tint.opacity(0.10)))
        .overlay(Capsule().strokeBorder(tint.opacity(0.18), lineWidth: 1))
        .accessibilityLabel(pinging ? "正在测速" : "\(prefix) 延迟 \(milliseconds.map(String.init) ?? "未知") 毫秒")
    }
}

// MARK: - Form controls

public struct KumoField: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    var hint: String?
    var isSecure: Bool
    var monospaced: Bool
    @KumoState private var reveal = false

    public init(
        _ label: String,
        placeholder: String = "",
        text: Binding<String>,
        hint: String? = nil,
        isSecure: Bool = false,
        monospaced: Bool = false
    ) {
        self.label = label
        self.placeholder = placeholder
        self._text = text
        self.hint = hint
        self.isSecure = isSecure
        self.monospaced = monospaced
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(label)
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .foregroundStyle(KumoPalette.inkSecondary)
            HStack(spacing: 8) {
                ZStack(alignment: .leading) {
                    if text.isEmpty {
                        Text(placeholder)
                            .font(fieldFont)
                            .foregroundStyle(KumoPalette.inkTertiary.opacity(0.84))
                            .lineLimit(1)
                            .allowsHitTesting(false)
                    }
                    Group {
                        if isSecure && !reveal {
                            SecureField("", text: $text)
                        } else {
                            TextField("", text: $text)
                        }
                    }
                    .textFieldStyle(.plain)
                    .font(fieldFont)
                    .foregroundStyle(KumoPalette.ink)
                    .kumoTextInput()
                }
                if isSecure {
                    Button {
                        reveal.toggle()
                    } label: {
                        Image(systemName: reveal ? "eye.slash" : "eye")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(KumoPalette.inkTertiary)
                            .frame(width: 25, height: 28)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(reveal ? "隐藏内容" : "显示内容")
                }
            }
            .padding(.horizontal, 13)
            .frame(height: 42)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(KumoPalette.surfaceRaised)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(KumoPalette.hairlineStrong, lineWidth: 1)
            )
            if let hint, !hint.isEmpty {
                Text(hint)
                    .font(.system(size: 10.5, weight: .regular, design: .rounded))
                    .foregroundStyle(KumoPalette.inkTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var fieldFont: Font {
        .system(size: 13.5, weight: .medium, design: monospaced ? .monospaced : .rounded)
    }
}

public struct KumoSearchField: View {
    let placeholder: String
    @Binding var text: String
    var width: CGFloat?

    public init(_ placeholder: String, text: Binding<String>, width: CGFloat? = nil) {
        self.placeholder = placeholder
        self._text = text
        self.width = width
    }

    public var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(KumoPalette.inkTertiary)
            ZStack(alignment: .leading) {
                if text.isEmpty {
                    Text(placeholder)
                        .font(.system(size: 12.5, weight: .regular, design: .rounded))
                        .foregroundStyle(KumoPalette.inkTertiary)
                        .lineLimit(1)
                }
                TextField("", text: $text)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5, weight: .medium, design: .rounded))
                    .foregroundStyle(KumoPalette.ink)
                    .kumoTextInput()
            }
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(KumoPalette.inkTertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 11)
        .frame(height: 35)
        .frame(width: width)
        .background(Capsule().fill(KumoPalette.surfaceRaised))
        .overlay(Capsule().strokeBorder(KumoPalette.hairline, lineWidth: 1))
    }
}

public struct KumoSelectField: View {
    let label: String
    @Binding var selection: String
    let options: [String]
    var titles: [String: String] = [:]
    @KumoState private var isExpanded = false

    public init(
        _ label: String,
        selection: Binding<String>,
        options: [String],
        titles: [String: String] = [:]
    ) {
        self.label = label
        self._selection = selection
        self.options = options
        self.titles = titles
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(label)
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .foregroundStyle(KumoPalette.inkSecondary)
            Menu {
                ForEach(options, id: \.self) { option in
                    Button {
                        selection = option
                    } label: {
                        if option == selection {
                            Label(display(option), systemImage: "checkmark")
                        } else {
                            Text(display(option))
                        }
                    }
                }
            } label: {
                HStack {
                    Text(display(selection))
                        .font(.system(size: 13.5, weight: .medium, design: .rounded))
                        .foregroundStyle(KumoPalette.ink)
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(KumoPalette.inkTertiary)
                }
                .padding(.horizontal, 13)
                .frame(height: 42)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(KumoPalette.surfaceRaised)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(KumoPalette.hairlineStrong, lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            }
            .buttonStyle(.plain)
            .popover(isPresented: $isExpanded, arrowEdge: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(options, id: \.self) { option in
                        Button {
                            selection = option
                            isExpanded = false
                        } label: {
                            HStack(spacing: 8) {
                                Text(display(option))
                                    .font(.system(size: 12.5, weight: .medium, design: .rounded))
                                    .foregroundStyle(option == selection ? KumoPalette.accent : KumoPalette.ink)
                                Spacer(minLength: 12)
                                if option == selection {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 10, weight: .heavy))
                                        .foregroundStyle(KumoPalette.accent)
                                }
                            }
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(option == selection ? KumoPalette.accent.opacity(0.09) : Color.clear)
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(6)
                .frame(minWidth: 210)
                .background(KumoPalette.surfaceRaised)
            }
        }
    }

    private func display(_ option: String) -> String {
        titles[option] ?? option
    }
}

public struct KumoFilterChip: View {
    let title: String
    var count: Int?
    let selected: Bool
    let action: () -> Void

    public init(_ title: String, count: Int? = nil, selected: Bool, action: @escaping () -> Void) {
        self.title = title
        self.count = count
        self.selected = selected
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                if let count {
                    Text("\(count)")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .opacity(0.72)
                }
            }
            .foregroundStyle(selected ? KumoPalette.accentInk : KumoPalette.inkSecondary)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(
                Capsule(style: .continuous)
                    .fill(selected ? KumoPalette.accent : KumoPalette.surfaceRaised)
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(selected ? Color.clear : KumoPalette.hairline, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

public struct KumoSwitchRow: View {
    let icon: String
    let iconTint: Color
    let title: String
    let detail: String
    @Binding var isOn: Bool

    public init(
        icon: String,
        iconTint: Color = KumoPalette.accent,
        title: String,
        detail: String,
        isOn: Binding<Bool>
    ) {
        self.icon = icon
        self.iconTint = iconTint
        self.title = title
        self.detail = detail
        self._isOn = isOn
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(iconTint.opacity(0.11))
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(iconTint)
            }
            .frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(KumoPalette.ink)
                Text(detail)
                    .font(.system(size: 11.5, weight: .regular, design: .rounded))
                    .foregroundStyle(KumoPalette.inkTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 10)
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(KumoPalette.accent)
        }
    }
}

// MARK: - Empty state

public struct EmptyStatePanel: View {
    let icon: String
    let title: String
    let detail: String

    public init(icon: String, title: String, detail: String) {
        self.icon = icon
        self.title = title
        self.detail = detail
    }

    public var body: some View {
        VStack(spacing: 13) {
            ZStack {
                Circle()
                    .fill(KumoPalette.surfaceRaised)
                Circle()
                    .strokeBorder(KumoPalette.hairlineStrong, lineWidth: 1)
                Image(systemName: icon)
                    .font(.system(size: 21, weight: .medium))
                    .foregroundStyle(KumoPalette.inkSecondary)
            }
            .frame(width: 58, height: 58)
            Text(title)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(KumoPalette.ink)
            Text(detail)
                .font(.system(size: 12.5, weight: .regular, design: .rounded))
                .foregroundStyle(KumoPalette.inkSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .frame(maxWidth: 330)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 38)
        .padding(.horizontal, 24)
    }
}
