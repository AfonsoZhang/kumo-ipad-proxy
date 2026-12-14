import KumoKit
import SwiftUI

@main
struct KumoApp: App {
    @StateObject private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let store = KumoStore(fileURL: KumoAppPaths.storeURL)
        let controller = TunnelController()
        _model = StateObject(wrappedValue: AppModel(store: store, controller: controller))
    }

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
                .task {
                    await model.bootstrap()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    guard newPhase == .active else { return }
                    Task { await model.refreshTunnelState() }
                }
        }
    }
}

enum KumoAppPaths {
    static var storeURL: URL {
        if let container = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: KumoConstants.appGroupIdentifier
        ) {
            return container.appendingPathComponent(KumoConstants.stateFileName)
        }
        // Keeps the UI usable when the project is opened without the App Group
        // capability. The tunnel controller will still require the real App Group.
        let directory = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0].appendingPathComponent("Kumo", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent(KumoConstants.stateFileName)
    }
}
