import SwiftUI

/// One action of the quick menu, on a paper card.
struct QuickMenuRowView: View {
    let title: String
    var detail: String?
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.medium - 2) {
                Image(systemName: systemImage).foregroundStyle(Palette.accent).frame(width: 18)
                    .accessibilityHidden(true)
                Text(title).fontWeight(.medium)
                Spacer()
                if let detail { Text(detail).font(.caption).foregroundStyle(.secondary) }
            }
            .padding(.horizontal, Spacing.medium)
            .padding(.vertical, Spacing.small + 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.hoverPlain(in: RoundedRectangle(cornerRadius: Radius.card)))
        .nauticalCard()
    }
}
