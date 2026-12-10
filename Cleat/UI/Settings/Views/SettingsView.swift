import SwiftUI

struct SettingsView: View {
    var body: some View {
        ContentUnavailableView("No Settings Yet", systemImage: "gearshape")
            .frame(width: LayoutSize.settingsWidth, height: LayoutSize.settingsHeight)
    }
}
