import SwiftUI

/// The tile at the start of a header: the app's icon when it has one, else the Cleat.
struct QuickMenuIconView: View {
    let image: NSImage?
    var size: CGFloat = LayoutSize.quickMenuIcon

    var body: some View {
        if let image {
            AppIconTileView(image: image, size: size)
        } else {
            CleatGlyphView()
                .frame(width: size * LayoutSize.glyphWidthRatio, height: size * LayoutSize.glyphHeightRatio)
                .foregroundStyle(Palette.onPetrol)
                .frame(width: size, height: size)
                .background(Palette.petrolRaised, in: RoundedRectangle(cornerRadius: size * Radius.platformTileRatio))
                .accessibilityHidden(true)
        }
    }
}
