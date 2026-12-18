import SwiftUI

struct ComposerChipView: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.tiny) {
                if isSelected {
                    Image(systemName: "checkmark").font(.caption2.weight(.bold)).foregroundStyle(Palette.accent)
                        .accessibilityHidden(true)
                }
                Text(title).fontWeight(isSelected ? .semibold : .regular).lineLimit(1)
            }
            .padding(.horizontal, Spacing.medium)
            .padding(.vertical, Spacing.small - 2)
            .nauticalChoice(isSelected: isSelected, in: Capsule())
        }
        .buttonStyle(.hoverPlain(in: Capsule()))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
