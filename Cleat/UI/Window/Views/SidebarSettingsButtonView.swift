import SwiftUI

/// Opens Settings from the foot of the sidebar.
struct SidebarSettingsButtonView: View {
    var body: some View {
        SettingsLink {
            Label("Settings", systemImage: "slider.horizontal.3")
                .foregroundStyle(Palette.onPetrol)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Spacing.small)
                .padding(.vertical, Spacing.small - 1)
                .contentShape(Rectangle())
                .hoverHighlight()
        }
        .buttonStyle(.plain)
        .padding(.horizontal, Spacing.medium)
        .padding(.vertical, Spacing.small)
        .help("Settings (⌘,)")
    }
}
