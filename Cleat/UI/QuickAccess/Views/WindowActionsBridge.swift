import SwiftUI

/// Hands the window and Settings actions to the floating Cleat, whose panels sit outside any
/// scene and so cannot open scenes themselves. It lives in the menu bar item's label, which
/// always exists.
struct WindowActionsBridge: View {
    let model: QuickAccessViewModel
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .onAppear {
                model.openWindow = {
                    openWindow(id: SceneID.main)
                    NSApp.activate()
                }
                model.openSettings = {
                    openSettings()
                    NSApp.activate()
                }
            }
    }
}
