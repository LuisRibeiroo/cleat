import SwiftUI

struct MenuContentView: View {
    let model: MenuViewModel
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        MenuRunsSection(model: model, openWindow: openCleat)
        MenuRecordingsSection(model: model)
        MenuDevicesSection(model: model)
        Divider()
        Button("Open Cleat", action: openCleat)
        Button("Settings…") {
            openSettings()
            NSApp.activate()
        }
        Divider()
        Button("Quit Cleat") {
            NSApp.terminate(nil)
        }
    }

    private func openCleat() {
        openWindow(id: SceneID.main)
        NSApp.activate()
    }
}
