import SwiftUI

/// One of a few exclusive choices, with what it means written on it.
struct ChoiceCardView: View {
    let title: String
    let note: String
    var symbol: String?
    var fill = Palette.paper
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.medium) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.title3)
                        .foregroundStyle(isSelected ? Palette.accent : .secondary)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: Spacing.tiny) {
                    Text(title).fontWeight(.semibold)
                    if !note.isEmpty { Text(note).font(.caption).foregroundStyle(.secondary) }
                }
            }
            .multilineTextAlignment(.leading)
            .padding(Spacing.medium)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .nauticalChoice(isSelected: isSelected, in: RoundedRectangle(cornerRadius: Radius.card), fill: fill)
        }
        .buttonStyle(.hoverPlain(in: RoundedRectangle(cornerRadius: Radius.card)))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
