import SwiftUI

struct SettingsSidebarView: View {
    @Bindable var navigation: WindowNavigation
    /// Shown on Tool Paths, so a tool that does not work is seen from any category.
    let toolProblems: Int

    var body: some View {
        List(SettingsCategory.allCases, selection: $navigation.settingsCategory) { category in
            SettingsCategoryRowView(category: category, badge: category == .toolPaths ? toolProblems : 0)
                .tag(category)
                .nauticalSidebarRow(isSelected: navigation.settingsCategory == category)
        }
        .toolbar(removing: .sidebarToggle)
        .nauticalSidebar(width: LayoutSize.settingsSidebarWidth)
    }
}
