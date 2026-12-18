import SwiftUI

struct MenuHeaderView: View {
    let model: MenuViewModel
    let openCleat: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: Spacing.medium - 2) {
            Image(AppIconAsset.name(isDark: colorScheme == .dark))
                .resizable().scaledToFit()
                .frame(width: LayoutSize.menuAppIcon, height: LayoutSize.menuAppIcon)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: Spacing.small - 2) {
                    Text("Cleat").font(.headline).foregroundStyle(.white)
                    if let version = model.version {
                        MenuVersionBadgeView(version: version, hasUpdate: model.hasUpdate)
                    }
                }
                Text(model.summary).font(.caption).foregroundStyle(Palette.onPetrolSecondary)
            }
            Spacer(minLength: Spacing.small)
            openButton
        }
        .padding(.horizontal, Spacing.medium + Spacing.tiny / 2)
        .padding(.vertical, Spacing.medium)
        .background(Palette.petrol)
    }

    private var openButton: some View {
        Button(action: openCleat) {
            HStack(spacing: Spacing.tiny + 1) {
                Text("Open Cleat")
                Image(systemName: "arrow.up.right").accessibilityHidden(true)
            }
        }
        .buttonStyle(.hoverBordered)
        .controlSize(.small)
        .tint(.white)
        .foregroundStyle(.white)
        .hoverHighlight(wash: Palette.onPetrolSelection)
    }
}
