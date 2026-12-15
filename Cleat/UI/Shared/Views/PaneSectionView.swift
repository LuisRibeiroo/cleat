import SwiftUI

/// A titled group of rows on a paper card, with a hairline between rows. It is the section of
/// Settings, Onboarding and the sheets (ADR-0008).
struct PaneSectionView<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small - 2) {
            Text(title)
                .font(.caption.weight(.semibold))
                .textCase(.uppercase)
                .foregroundStyle(.secondary)
                .padding(.leading, Spacing.tiny)
            VStack(spacing: 0) {
                Group(subviews: content) { rows in
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        if index > 0 { Divider().overlay(Palette.line) }
                        row.padding(.horizontal, Spacing.medium + 2).padding(.vertical, Spacing.medium - 2)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .nauticalCard()
        }
    }
}
