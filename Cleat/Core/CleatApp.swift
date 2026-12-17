import SwiftUI

@main
struct CleatApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let app: AppEnvironment
    private let opensWindow: Bool
    private let quickAccess: QuickAccessViewModel

    init() {
        let options = LaunchOptions.current
        #if !DEBUG
        // Before anything else: a second copy must not touch the data or the socket.
        if !options.isRunningTests { SingleInstance.claimOrExit(directory: options.dataDirectory) }
        #endif
        app = AppEnvironment(dataDirectory: options.dataDirectory)
        AppDelegate.runs = app.runs
        AppDelegate.recordings = app.recordings
        AppDelegate.deviceLogs = app.deviceLogs
        AppDelegate.preferences = app.preferences
        quickAccess = QuickAccessViewModel(menu: app.menu, preferences: app.preferences)
        // Tests have no screen to put a floating panel on.
        if !options.isRunningTests {
            AppDelegate.quickAccess = QuickAccessController(model: quickAccess)
            AppDelegate.agent = app.agent
            app.agent.windows = AgentWindowActions(
                openWindow: { [quickAccess] in quickAccess.openWindow() },
                openSettings: { [quickAccess] in quickAccess.openSettings() })
            #if !DEBUG
            SingleInstance.onSecondLaunch { [quickAccess] in quickAccess.openWindow() }
            #endif
        }
        // The test host must not delete the real Log Files of this Mac.
        if !options.isRunningTests {
            app.startLogRetention()
            app.startUpdateChecks()
        }
        #if DEBUG
        if options.floodsLogs { app.startLogFlood() }
        quickAccess.visibilityOverride = switch options.quickAccess {
        case "always": .always
        case "running": .whileRunning
        case "off": .off
        default: nil
        }
        if let path = options.fullscreenTest { DebugFullscreenTest.run(writingTo: path) }
        if let path = options.projectToAdd { app.projectsModel.add(path: path) }
        if let tool = options.tool { Task { [app] in await app.run(debugTool: tool) } }
        #endif
        // Onboarding opens on first launch (US-002).
        opensWindow = options.opensWindow || (!app.settings.hasSavedSettings && !options.isRunningTests)
    }

    var body: some Scene {
        MenuBarExtra {
            MenuContentView(model: app.menu, quickAccess: quickAccess)
        } label: {
            Image(nsImage: .menuBarIcon(badge: app.menu.icon.badge))
                .accessibilityLabel(app.menu.icon.title)
                .background(WindowActionsBridge(model: quickAccess))
        }
        .menuBarExtraStyle(.window)

        Window("Cleat", id: SceneID.main) {
            MainWindowView(app: app)
        }
        .defaultSize(width: LayoutSize.windowWidth, height: LayoutSize.windowHeight)
        .defaultLaunchBehavior(opensWindow ? .presented : .suppressed)
        .restorationBehavior(.disabled)

        #if DEBUG
        // The popover's content in a window, since nothing outside the app can click the menu bar item.
        Window("Popover Preview", id: "popover-preview") {
            MenuContentView(model: app.menu, quickAccess: quickAccess)
        }
        .defaultLaunchBehavior(LaunchOptions.current.previewsPopover ? .presented : .suppressed)
        .windowResizability(.contentSize)
        .restorationBehavior(.disabled)

        // Settings in a window, to open it without the menu bar item.
        Window("Settings Preview", id: "settings-preview") {
            SettingsView(
                navigation: app.navigation, model: app.toolSettings, preferences: app.preferences,
                commandLine: app.commandLine, updates: app.updates)
                .tint(Palette.accent)
        }
        .defaultLaunchBehavior(LaunchOptions.current.previewsSettings ? .presented : .suppressed)
        .windowResizability(.contentSize)
        .restorationBehavior(.disabled)
        #endif

        Settings {
            SettingsView(
                navigation: app.navigation, model: app.toolSettings, preferences: app.preferences,
                commandLine: app.commandLine, updates: app.updates)
                .tint(Palette.accent)
        }
    }
}

enum SceneID {
    static let main = "main"
}
