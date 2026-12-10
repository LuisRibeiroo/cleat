import SwiftUI

struct MenuContentView: View {
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Button("Open Cleat") {
            openWindow(id: SceneID.main)
            NSApp.activate()
        }
        Button("Settings…") {
            openSettings()
            NSApp.activate()
        }
        Divider()
        Button("Quit Cleat") {
            NSApp.terminate(nil)
        }
    }
}
