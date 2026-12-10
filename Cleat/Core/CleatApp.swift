import SwiftUI

@main
struct CleatApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("Cleat", systemImage: "square.stack.3d.up") {
            MenuContentView()
        }

        Window("Cleat", id: SceneID.main) {
            MainWindowView()
        }
        .defaultSize(width: LayoutSize.windowWidth, height: LayoutSize.windowHeight)
        .defaultLaunchBehavior(LaunchOptions.current.opensWindow ? .presented : .suppressed)
        .restorationBehavior(.disabled)

        Settings {
            SettingsView()
        }
    }
}

enum SceneID {
    static let main = "main"
}
