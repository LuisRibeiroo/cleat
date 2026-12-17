import SwiftUI

/// One category: its symbol on a colored tile, its name and how many problems it has.
struct SettingsCategoryRowView: View {
    let category: SettingsCategory
    let badge: Int

    var body: some View {
        HStack(spacing: Spacing.small) {
            Image(systemName: category.symbol)
                .font(.caption)
                .foregroundStyle(Palette.onTile)
                .frame(width: LayoutSize.categoryIcon, height: LayoutSize.categoryIcon)
                .background(color, in: RoundedRectangle(cornerRadius: Radius.tile))
                .accessibilityHidden(true)
            Text(category.title).foregroundStyle(Palette.onPetrol)
            Spacer(minLength: 0)
            if badge > 0 {
                Text(badge.formatted())
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Palette.onWarn)
                    .padding(.horizontal, Spacing.tiny + 2)
                    .background(Palette.warn, in: Capsule())
                    .accessibilityLabel("\(badge) need attention")
            }
        }
    }

    private var color: Color {
        switch category {
        case .general: Palette.accent
        case .floatingCleat: Palette.good
        case .logs: Palette.violet
        case .capture: Palette.ios
        case .toolPaths: Palette.warn
        case .commandLine: Palette.slate
        case .updates: Palette.bad
        }
    }
}
