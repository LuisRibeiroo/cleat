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
        AppDelegate.recordings = app.recordings
        AppDelegate.deviceLogs = app.deviceLogs
        // The test host must not delete the real Log Files of this Mac.
        if !options.isRunningTests {
            app.startLogRetention()
            app.menu.start()
        }
        #if DEBUG
        if options.floodsLogs { app.startLogFlood() }
        if let path = options.projectToAdd { app.projectsModel.add(path: path) }
        if let tool = options.tool { Task { [app] in await app.run(debugTool: tool) } }
        #endif
        // Onboarding opens on first launch (US-002).
        opensWindow = options.opensWindow || (!app.settings.hasSavedSettings && !options.isRunningTests)
    }

    var body: some Scene {
        MenuBarExtra {
            MenuContentView(model: app.menu)
        } label: {
            Image(nsImage: .menuBarIcon(badge: app.menu.icon.badge))
                .accessibilityLabel(app.menu.icon.title)
        }

        Window("Cleat", id: SceneID.main) {
            MainWindowView(app: app)
        }
        .defaultSize(width: LayoutSize.windowWidth, height: LayoutSize.windowHeight)
        .defaultLaunchBehavior(opensWindow ? .presented : .suppressed)
        .restorationBehavior(.disabled)

        Settings {
            SettingsView(model: app.toolSettings, preferences: app.preferences)
        }
    }
}

enum SceneID {
    static let main = "main"
}
