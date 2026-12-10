import SwiftUI

@main
struct CleatApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let app: AppEnvironment
    private let opensWindow: Bool

    init() {
        let options = LaunchOptions.current
        app = AppEnvironment(dataDirectory: options.dataDirectory)
        AppDelegate.runs = app.runs
        #if DEBUG
        if options.floodsLogs { app.startLogFlood() }
        if let path = options.projectToAdd { app.projectsModel.add(path: path) }
        #endif
        // Onboarding opens on first launch (US-002).
        opensWindow = options.opensWindow || (!app.settings.hasSavedSettings && !options.isRunningTests)
    }

    var body: some Scene {
        MenuBarExtra("Cleat", systemImage: "square.stack.3d.up") {
            MenuContentView()
        }

        Window("Cleat", id: SceneID.main) {
            MainWindowView(app: app)
        }
        .defaultSize(width: LayoutSize.windowWidth, height: LayoutSize.windowHeight)
        .defaultLaunchBehavior(opensWindow ? .presented : .suppressed)
        .restorationBehavior(.disabled)

        Settings {
            SettingsView(model: app.toolSettings, logs: app.logSettings)
        }
    }
}

enum SceneID {
    static let main = "main"
}
