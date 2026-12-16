import SwiftUI

/// The card of a Run: a head washed in the color of its state, saying it, over what it is.
/// Clicking it outside its buttons does `action`.
struct MenuStateCardView<Trailing: View, Content: View>: View {
    let tone: StatusTone
    let title: String
    let action: () -> Void
    @ViewBuilder let trailing: Trailing
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            band
            VStack(alignment: .leading, spacing: Spacing.small) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Spacing.medium)
        }
        .hoverHighlight(radius: Radius.card)
        .background(Palette.paper)
        .clipShape(shape)
        .overlay(shape.stroke(tone.fill.opacity(Tint.border)))
        .onRowTap(perform: action)
        .padding(.horizontal, Spacing.medium)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Radius.card) }

    private var band: some View {
        HStack(spacing: Spacing.small) {
            Circle().fill(tone.fill)
                .frame(width: LayoutSize.menuBandDot, height: LayoutSize.menuBandDot)
                .accessibilityHidden(true)
            Text(title).font(.body.weight(.bold))
            Spacer()
            trailing.font(.body.weight(.semibold).monospacedDigit())
        }
        .foregroundStyle(tone.text)
        .padding(.horizontal, Spacing.medium)
        .padding(.vertical, Spacing.small)
        .background(tone.fill.opacity(Tint.band))
    }
}
