import AppKit
import SwiftUI
import KumoKit

@main
struct KumoPreviewMain {
    @MainActor
    static func main() {
        NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
        runInteractivePreview()
    }

    @MainActor
    private static func runInteractivePreview() {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        let delegate = PreviewAppDelegate()
        app.delegate = delegate
        app.run()
    }
}

@MainActor
final class PreviewAppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.appearance = NSAppearance(named: .darkAqua)
        let scenario = ProcessInfo.processInfo.environment["KUMO_PREVIEW_SCENARIO"] ?? "dashboard"
        let model = PreviewScenario.model(named: scenario)
        let root = RootView(model: model).environment(\.colorScheme, .dark)
        let hosting = NSHostingView(rootView: root)
        let requestedSize = processPreviewSize()
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: requestedSize),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Kumo — iPad Preview\(scenario == "dashboard" ? "" : " · \(scenario)")"
        window.minSize = NSSize(width: 834, height: 600)
        window.contentView = hosting
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        self.window = window

        let mainMenu = NSMenu()
        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit Kumo Preview", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        NSApp.mainMenu = mainMenu
        NSApp.activate(ignoringOtherApps: true)
    }

    private func processPreviewSize() -> NSSize {
        let raw = ProcessInfo.processInfo.environment["KUMO_PREVIEW_SIZE"] ?? "1194x834"
        let parts = raw.lowercased().split(separator: "x")
        if parts.count == 2,
           let width = Double(parts[0]), let height = Double(parts[1]),
           width >= 740, height >= 600 {
            return NSSize(width: width, height: height)
        }
        return NSSize(width: 1194, height: 834)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@MainActor
enum PreviewScenario {
    static func model(named name: String) -> AppModel {
        switch name {
        case "disconnected":
            return AppModel.preview(phase: .disconnected, route: .dashboard)
        case "nodes":
            return AppModel.preview(phase: .connected, route: .nodes)
        case "routing":
            return AppModel.preview(phase: .connected, route: .routing)
        case "logs":
            return AppModel.preview(phase: .connected, route: .logs)
        case "settings":
            return AppModel.preview(phase: .connected, route: .settings)
        case "add-miya":
            let model = AppModel.preview(phase: .disconnected, route: .nodes)
            model.openMiyaProfile()
            return model
        case "edit-vmess":
            let model = AppModel.preview(phase: .disconnected, route: .nodes)
            model.modal = .editProfile(model.profiles[1].id)
            return model
        case "import":
            let model = AppModel.preview(phase: .disconnected, route: .nodes)
            model.openImport()
            return model
        case "onboarding":
            return AppModel(
                store: KumoStore.temporary(name: "onboarding-window"),
                controller: PreviewTunnelController()
            )
        case "empty":
            let model = AppModel(
                store: KumoStore.temporary(name: "empty-window"),
                controller: PreviewTunnelController(),
                initialState: PersistedState(settings: AppSettings(onboardingComplete: true))
            )
            model.route = .nodes
            return model
        default:
            return AppModel.preview(phase: .connected, route: .dashboard)
        }
    }
}
