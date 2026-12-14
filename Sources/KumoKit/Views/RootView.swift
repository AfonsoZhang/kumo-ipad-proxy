import SwiftUI

public struct RootView: View {
    @ObservedObject public var model: AppModel

    public init(model: AppModel) {
        self.model = model
    }

    public var body: some View {
        GeometryReader { proxy in
            let compact = proxy.size.width < 740
            ZStack(alignment: .bottom) {
                KumoBackdrop()

                if compact {
                    VStack(spacing: 0) {
                        detailArea
                        CompactTabBar(model: model)
                    }
                } else {
                    HStack(spacing: 0) {
                        SidebarView(model: model)
                        detailArea
                    }
                }

                if shouldShowOnboarding {
                    OnboardingOverlay(model: model)
                        .zIndex(10)
                }

                if let modal = model.modal {
                    modalLayer(modal, size: proxy.size)
                        .zIndex(20)
                }

                if let toast = model.toast {
                    toastView(toast)
                        .padding(.bottom, compact ? 76 : 24)
                        .zIndex(30)
                }
            }
        }
        .background(KumoPalette.canvas)
        .preferredColorScheme(.dark)
        .alert(
            "Kumo",
            isPresented: Binding(
                get: { model.errorMessage != nil },
                set: { if !$0 { model.errorMessage = nil } }
            )
        ) {
            Button("知道了", role: .cancel) {
                model.errorMessage = nil
            }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    private var shouldShowOnboarding: Bool {
        !model.settings.onboardingComplete && model.profiles.isEmpty
    }

    @ViewBuilder
    private var detailArea: some View {
        Group {
            switch model.route {
            case .dashboard:
                DashboardView(model: model)
            case .nodes:
                NodesView(model: model)
            case .routing:
                RoutingView(model: model)
            case .logs:
                LogsView(model: model)
            case .settings:
                SettingsView(model: model)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.clear)
    }

    // MARK: - Modal layer

    @ViewBuilder
    private func modalLayer(_ modal: ModalRoute, size: CGSize) -> some View {
        ZStack {
            Color.black.opacity(0.64)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {
                    model.dismissModal()
                }

            Group {
                switch modal {
                case let .addProfile(template):
                    ProfileEditorView(model: model, initial: template)
                case let .editProfile(id):
                    if let profile = model.profiles.first(where: { $0.id == id }) {
                        ProfileEditorView(model: model, initial: profile)
                    } else {
                        EmptyView()
                    }
                case .importContent:
                    ImportView(model: model)
                }
            }
            .frame(width: modalWidth(for: modal, in: size), height: modalHeight(for: modal, in: size))
            .background(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(KumoPalette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(KumoPalette.hairlineStrong, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .shadow(color: .black.opacity(0.55), radius: 42, x: 0, y: 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .transition(.opacity)
    }

    private func modalWidth(for modal: ModalRoute, in size: CGSize) -> CGFloat {
        let preferred: CGFloat
        switch modal {
        case .importContent: preferred = 682
        case .addProfile, .editProfile: preferred = 724
        }
        return min(preferred, max(460, size.width - 46))
    }

    private func modalHeight(for modal: ModalRoute, in size: CGSize) -> CGFloat {
        let preferred: CGFloat
        switch modal {
        case .importContent: preferred = 700
        case .addProfile, .editProfile: preferred = 760
        }
        return min(preferred, max(460, size.height - 40))
    }

    // MARK: - Toast

    private func toastView(_ toast: ToastMessage) -> some View {
        HStack(spacing: 8) {
            Image(systemName: toast.systemImage)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(KumoPalette.accent)
            Text(toast.text)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(KumoPalette.ink)
                .lineLimit(2)
        }
        .padding(.horizontal, 15)
        .frame(minHeight: 38)
        .background(
            Capsule(style: .continuous)
                .fill(KumoPalette.surfaceHigh)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(KumoPalette.hairlineStrong, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.35), radius: 18, x: 0, y: 8)
    }
}
