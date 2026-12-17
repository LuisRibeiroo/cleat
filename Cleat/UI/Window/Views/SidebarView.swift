import SwiftUI

/// The sections of the window, over the petrol blue.
struct SidebarView: View {
    @Bindable var navigation: WindowNavigation

    var body: some View {
        List(SidebarSection.allCases, selection: $navigation.section) { section in
            Label(section.title, systemImage: section.symbol)
                .foregroundStyle(Palette.onPetrol)
                .tag(section)
                .nauticalSidebarRow(isSelected: navigation.section == section)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { SidebarSettingsButtonView() }
        .nauticalSidebar()
    }
}
