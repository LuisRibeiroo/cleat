import SwiftUI

/// A small round button of the tab strip.
struct QuickMenuTabButtonView: View {
    let title: String
    let systemImage: String
    let size: CGFloat
    var fill = Palette.onTile.opacity(Tint.tabButton)
    var ink = Palette.onPetrol
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: size * LayoutSize.roundButtonSymbolRatio, weight: .bold))
                .foregroundStyle(ink)
                .frame(width: size, height: size)
                .background(fill, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.hoverPlain(in: Circle()))
        .help(title)
        .accessibilityLabel(title)
    }
}
