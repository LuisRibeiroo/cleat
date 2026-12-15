import SwiftUI

struct SettingsView: View {
    let model: ToolPathsViewModel
    let preferences: PreferencesViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.large) {
                PaneHeaderView(title: "Settings", iconSize: LayoutSize.settingsIcon)
                AppearanceSettingsSection(model: preferences)
                QuickAccessSettingsSection(model: preferences)
                LogSettingsSection(model: preferences)
                CaptureSettingsSection(model: preferences)
                ToolPathsSection(model: model)
                HStack {
                    Button("Detect again") { Task { await model.detectAgain() } }
                        .disabled(model.isDetecting)
                    if model.isDetecting { ProgressView().controlSize(.small) }
                }
            }
            .padding(Spacing.large)
        }
        .nauticalSurface()
        .frame(width: LayoutSize.settingsWidth, height: LayoutSize.settingsHeight)
        .task { await model.load() }
    }
}
