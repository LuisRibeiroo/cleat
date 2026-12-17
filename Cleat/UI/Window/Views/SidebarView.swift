import SwiftUI

/// The sections of the window, over the petrol blue.
struct SidebarView: View {
    @Bindable var navigation: WindowNavigation

    var body: some View {
        List(SidebarSection.allCases, selection: $navigation.section) { section in
            Label(section.title, systemImage: section.symbol)
                .foregroundStyle(Palette.onPetrol)
                .tag(section)
                .listRowBackground(
                    RoundedRectangle(cornerRadius: Radius.control)
                        .fill(navigation.section == section ? Palette.onPetrolSelection : .clear)
                        .padding(.horizontal, Spacing.small))
        }
        .scrollContentBackground(.hidden)
        .safeAreaInset(edge: .bottom, spacing: 0) { SidebarSettingsButtonView() }
        .background(Palette.petrol)
        // Icons take the tint; over the petrol that is the light ink.
        .tint(Palette.onPetrol)
        .navigationSplitViewColumnWidth(LayoutSize.sidebarWidth)
    }
}
