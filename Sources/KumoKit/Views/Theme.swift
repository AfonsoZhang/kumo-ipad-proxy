import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

public extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255
        let green = Double((hex >> 8) & 0xFF) / 255
        let blue = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}

public enum KumoPalette {
    public static let canvas = Color(hex: 0x070B0C)
    public static let sidebar = Color(hex: 0x090E0F)
    public static let surface = Color(hex: 0x101617)
    public static let surfaceRaised = Color(hex: 0x151E1F)
    public static let surfaceHigh = Color(hex: 0x1B2627)
    public static let hairline = Color.white.opacity(0.075)
    public static let hairlineStrong = Color.white.opacity(0.14)

    public static let ink = Color(hex: 0xF1F7EE)
    public static let inkSecondary = Color(hex: 0x91A39A)
    public static let inkTertiary = Color(hex: 0x5F7369)

    public static let accent = Color(hex: 0xC8FF5A)
    public static let accentInk = Color(hex: 0x0D1508)
    public static let aqua = Color(hex: 0x64E8D7)
    public static let sky = Color(hex: 0x76C9FF)
    public static let amber = Color(hex: 0xFFBD6C)
    public static let coral = Color(hex: 0xFF7D6B)
    public static let violet = Color(hex: 0xB7A1FF)
    public static let pink = Color(hex: 0xFF8ED4)
    public static let good = Color(hex: 0x8EEB9B)

    public static let signalGradient = LinearGradient(
        colors: [Color(hex: 0xD7FF6E), Color(hex: 0x73F5C9)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public static let canvasGradient = LinearGradient(
        colors: [Color(hex: 0x0A1112), Color(hex: 0x070B0C)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public static func tint(for proto: ProxyProtocol) -> Color {
        switch proto {
        case .socks5: aqua
        case .http: sky
        case .shadowsocks: amber
        case .vmess: accent
        case .vless: violet
        case .trojan: coral
        case .hysteria2: pink
        }
    }

    public static func tint(for phase: TunnelPhase) -> Color {
        switch phase {
        case .connected: accent
        case .connecting, .disconnecting: amber
        case .disconnected: inkSecondary
        }
    }

    public static func tint(for level: LogLevel) -> Color {
        switch level {
        case .error: coral
        case .warn: amber
        case .info: aqua
        case .debug, .trace: inkSecondary
        }
    }

    public static func latencyTint(_ milliseconds: Int?) -> Color {
        guard let milliseconds else { return inkTertiary }
        if milliseconds < 90 { return accent }
        if milliseconds < 180 { return amber }
        return coral
    }
}

public enum KumoClipboard {
    public static var string: String? {
        #if os(iOS)
        UIPasteboard.general.string
        #elseif os(macOS)
        NSPasteboard.general.string(forType: .string)
        #else
        nil
        #endif
    }

    public static func set(_ string: String) {
        #if os(iOS)
        UIPasteboard.general.string = string
        #elseif os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(string, forType: .string)
        #endif
    }
}

/// A tiny DynamicProperty wrapper around SwiftUI.State.
///
/// Same runtime behaviour as `@State`, but it also compiles with command-line toolchains that
/// do not ship the SwiftUI macro plugin (the full Xcode project can still use any wrapper).
@propertyWrapper
public struct KumoState<Value>: DynamicProperty {
    private var storage: State<Value>

    public init(wrappedValue: Value) {
        storage = State(initialValue: wrappedValue)
    }

    public init(initialValue: Value) {
        storage = State(initialValue: initialValue)
    }

    public var wrappedValue: Value {
        get { storage.wrappedValue }
        nonmutating set { storage.wrappedValue = newValue }
    }

    public var projectedValue: Binding<Value> {
        Binding(
            get: { storage.wrappedValue },
            set: { storage.wrappedValue = $0 }
        )
    }
}

public extension View {
    /// Avoid smart punctuation / auto-capitalisation on IP addresses, UUIDs and domains.
    @ViewBuilder
    func kumoTextInput() -> some View {
        #if os(iOS)
        textInputAutocapitalization(.never)
            .autocorrectionDisabled(true)
            .keyboardType(.URL)
        #else
        autocorrectionDisabled(true)
        #endif
    }

    @ViewBuilder
    func kumoMenuStyle() -> some View {
        #if os(macOS)
        menuStyle(.borderlessButton)
        #else
        self
        #endif
    }
}

public struct KumoCardModifier: ViewModifier {
    var padding: CGFloat
    var radius: CGFloat
    var fill: Color
    var stroke: Color

    public func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(stroke, lineWidth: 1)
            )
    }
}

public extension View {
    func kumoCard(
        padding: CGFloat = 20,
        radius: CGFloat = 24,
        fill: Color = KumoPalette.surface,
        stroke: Color = KumoPalette.hairline
    ) -> some View {
        modifier(KumoCardModifier(padding: padding, radius: radius, fill: fill, stroke: stroke))
    }
}

public struct KumoBackdrop: View {
    public init() {}

    public var body: some View {
        ZStack {
            KumoPalette.canvasGradient
            RadialGradient(
                colors: [KumoPalette.accent.opacity(0.065), .clear],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 620
            )
            RadialGradient(
                colors: [KumoPalette.aqua.opacity(0.045), .clear],
                center: .bottomLeading,
                startRadius: 20,
                endRadius: 620
            )
            Canvas { context, size in
                let spacing: CGFloat = 28
                let dot = Path(ellipseIn: CGRect(x: 0, y: 0, width: 1.5, height: 1.5))
                var y: CGFloat = 18
                while y < size.height {
                    var x: CGFloat = 18
                    while x < size.width {
                        context.fill(dot.offsetBy(dx: x, dy: y), with: .color(.white.opacity(0.045)))
                        x += spacing
                    }
                    y += spacing
                }
            }
            .mask(
                LinearGradient(
                    colors: [.white.opacity(0.85), .white.opacity(0.22), .clear],
                    startPoint: .topTrailing,
                    endPoint: .bottomLeading
                )
            )
        }
        .ignoresSafeArea()
    }
}

/// A subtle dotted rule used between rows inside cards.
public struct KumoRowDivider: View {
    public init() {}

    public var body: some View {
        Rectangle()
            .fill(KumoPalette.hairline)
            .frame(height: 1)
    }
}

/// Used by responsive layouts. The closure is invoked from a GeometryReader on appear and size change.
public struct WidthReader: View {
    let onChange: (CGFloat) -> Void

    public init(onChange: @escaping (CGFloat) -> Void) {
        self.onChange = onChange
    }

    public var body: some View {
        GeometryReader { proxy in
            Color.clear
                .onAppear { onChange(proxy.size.width) }
                .onChange(of: proxy.size.width) { width in onChange(width) }
        }
    }
}
