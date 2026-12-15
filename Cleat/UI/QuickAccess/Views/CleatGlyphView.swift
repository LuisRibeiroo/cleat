import SwiftUI

/// The upright flat Cleat in one color, for headers.
struct CleatGlyphView: View {
    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / CleatGlyph.width, size.height / CleatGlyph.height)
            let transform = CGAffineTransform(scaleX: scale, y: scale)
            for part in CleatGlyph.parts {
                context.fill(
                    part.path.applying(transform), with: .foreground, style: FillStyle(eoFill: part.isEvenOdd))
            }
        }
    }
}
