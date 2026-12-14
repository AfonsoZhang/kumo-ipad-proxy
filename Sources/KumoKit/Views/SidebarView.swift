import SwiftUI

public struct SidebarView: View {
    @ObservedObject var model: AppModel

    public init(model: AppModel) {
        self.model = model
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            brand
                .padding(.horizontal, 20)
                .padding(.top, 28)
                .padding(.bottom, 30)

            Eyebrow("Workspace")
                .padding(.horizontal, 22)
                .padding(.bottom, 9)

            VStack(spacing: 4) {
                ForEach(AppRoute.allCases) { route in
                    SidebarNavRow(
                        route: route,
                        selected: model.route == route
                    ) {
                        model.route = route
                    }
                }
            }
            .padding(.horizontal, 12)

            Spacer(minLength: 20)

            sidebarFooter
                .padding(.horizontal, 14)
                .padding(.bottom, 18)
        }
        .frame(width: 224)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(
            ZStack {
                KumoPalette.sidebar
                LinearGradient(
                    colors: [KumoPalette.accent.opacity(0.035), .clear],
                    startPoint: .top,
                    endPoint: .center
                )
            }
        )
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(KumoPalette.hairline)
                .frame(width: 1)
        }
    }

    private var brand: some View {
        HStack(spacing: 10) {
            BrandMark(size: 38)
            VStack(alignment: .leading, spacing: 1) {
                Text("KUMO")
                    .font(.system(size: 19, weight: .heavy, design: .rounded))
                    .tracking(3.2)
                    .foregroundStyle(KumoPalette.ink)
                Text("PROXY WORKBENCH")
                    .font(.system(size: 7.5, weight: .semibold, design: .monospaced))
                    .tracking(1.25)
                    .foregroundStyle(KumoPalette.inkTertiary)
            }
        }
    }

    private var sidebarFooter: some View {
        VStack(spacing: 12) {
            Button {
                model.route = .nodes
            } label: {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 7) {
                        Circle()
                            .fill(KumoPalette.tint(for: model.phase))
                            .frame(width: 6, height: 6)
                            .shadow(
                                color: KumoPalette.tint(for: model.phase).opacity(model.isConnected ? 0.85 : 0),
                                radius: 4
                            )
                        Text(model.phase.title)
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(KumoPalette.tint(for: model.phase))
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(KumoPalette.inkTertiary)
                    }

                    if let profile = model.currentDisplayProfile {
                        HStack(spacing: 9) {
                            ProtocolTile(profile.proto, size: 34)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(profile.name)
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundStyle(KumoPalette.ink)
                                    .lineLimit(1)
                                Text(profile.proto.title)
                                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                    .foregroundStyle(KumoPalette.inkTertiary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                    } else {
                        HStack(spacing: 9) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(KumoPalette.accent.opacity(0.10))
                                Image(systemName: "plus")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(KumoPalette.accent)
                            }
                            .frame(width: 34, height: 34)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("添加第一个节点")
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundStyle(KumoPalette.ink)
                                Text("Miya IP / 导入订阅")
                                    .font(.system(size: 9.5, weight: .medium, design: .rounded))
                                    .foregroundStyle(KumoPalette.inkTertiary)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                        .fill(KumoPalette.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                        .strokeBorder(
                            model.isConnected ? KumoPalette.accent.opacity(0.2) : KumoPalette.hairline,
                            lineWidth: 1
                        )
                )
                .contentShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
            }
            .buttonStyle(.plain)

            HStack(spacing: 6) {
                Image(systemName: "shippingbox")
                    .font(.system(size: 9, weight: .semibold))
                Text("sing-box \(KumoConstants.engineVersion)")
                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                Spacer()
                Text("v1.0")
                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
            }
            .foregroundStyle(KumoPalette.inkTertiary)
            .padding(.horizontal, 4)
        }
    }
}

private struct SidebarNavRow: View {
    let route: AppRoute
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 11) {
                Image(systemName: route.systemImage)
                    .font(.system(size: 12.5, weight: .semibold))
                    .frame(width: 18)
                    .foregroundStyle(selected ? KumoPalette.accent : KumoPalette.inkTertiary)
                Text(route.title)
                    .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(selected ? KumoPalette.ink : KumoPalette.inkSecondary)
                Spacer(minLength: 0)
                if selected {
                    Circle()
                        .fill(KumoPalette.accent)
                        .frame(width: 5, height: 5)
                        .shadow(color: KumoPalette.accent.opacity(0.7), radius: 4)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 42)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(selected ? KumoPalette.surfaceRaised : Color.clear)
            )
            .overlay(alignment: .leading) {
                if selected {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(KumoPalette.accent)
                        .frame(width: 3, height: 17)
                        .offset(x: -1)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(selected ? KumoPalette.hairline : Color.clear, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(route.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

public struct CompactTabBar: View {
    @ObservedObject var model: AppModel

    public init(model: AppModel) {
        self.model = model
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(AppRoute.allCases) { route in
                Button {
                    model.route = route
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: route.systemImage)
                            .font(.system(size: 13, weight: .semibold))
                        Text(route.title)
                            .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(model.route == route ? KumoPalette.accent : KumoPalette.inkTertiary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(model.route == route ? KumoPalette.accent.opacity(0.075) : Color.clear)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(KumoPalette.sidebar)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(KumoPalette.hairline)
                .frame(height: 1)
        }
    }
}
