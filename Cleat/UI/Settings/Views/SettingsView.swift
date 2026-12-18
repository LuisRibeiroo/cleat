import SwiftUI

/// Settings: its categories on the left, the chosen one on the right.
struct SettingsView: View {
    let navigation: WindowNavigation
    let model: ToolPathsViewModel
    let preferences: PreferencesViewModel
    let commandLine: CommandLineViewModel
    let updates: UpdatesViewModel

    var body: some View {
        NavigationSplitView {
            SettingsSidebarView(navigation: navigation, toolProblems: model.problems.count)
        } detail: {
            pane.buttonStyle(.hoverAutomatic).navigationTitle(navigation.settingsCategory.title)
        }
        .frame(width: LayoutSize.settingsWidth, height: LayoutSize.settingsHeight)
        .task { await model.load() }
    }

    @ViewBuilder
    private var pane: some View {
        switch navigation.settingsCategory {
        case .general: GeneralSettingsView(model: preferences)
        case .floatingCleat: FloatingCleatSettingsView(model: preferences)
        case .logs: LogSettingsView(model: preferences)
        case .capture: CaptureSettingsView(model: preferences)
        case .toolPaths: ToolPathsSettingsView(model: model)
        case .commandLine: PaneScrollView { CommandLineSettingsSection(model: commandLine) }
        case .updates: PaneScrollView { UpdateSettingsSection(preferences: preferences, updates: updates) }
        }
    }
}
