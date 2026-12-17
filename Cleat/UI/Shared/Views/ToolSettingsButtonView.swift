import SwiftUI

/// Opens Settings on the Tool Paths.
struct ToolSettingsButtonView: View {
    var title: LocalizedStringKey = "Open Settings"
    @Environment(\.openSettings) private var openSettings
    @Environment(WindowNavigation.self) private var navigation: WindowNavigation?

    var body: some View {
        Button(title) {
            navigation?.settingsCategory = .toolPaths
            openSettings()
        }
    }
}
