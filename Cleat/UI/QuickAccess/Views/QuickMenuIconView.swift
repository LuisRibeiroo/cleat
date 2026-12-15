import SwiftUI

/// The tile at the start of a header: the app's icon when it has one, else the Cleat.
struct QuickMenuIconView: View {
    let image: NSImage?

    var body: some View {
        if let image {
            AppIconTileView(image: image, size: LayoutSize.quickMenuIcon)
        } else {
            CleatGlyphView()
                .frame(width: 22, height: 14)
                .foregroundStyle(Palette.onPetrol)
                .frame(width: LayoutSize.quickMenuIcon, height: LayoutSize.quickMenuIcon)
                .background(Palette.petrolRaised, in: RoundedRectangle(cornerRadius: Radius.control + 1))
                .accessibilityHidden(true)
        }
    }
}
