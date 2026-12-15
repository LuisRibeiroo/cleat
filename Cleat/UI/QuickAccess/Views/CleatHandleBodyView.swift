import SwiftUI

/// The flat Cleat of the floating handle, base against the right edge (the other edges turn the
/// whole handle). A white outline under the fills keeps it readable over light and dark windows
/// alike; the rope is green, like the cable. The box leaves room for the outline, so no tip is cut.
struct CleatHandleBodyView: View {
    let metrics: HandleMetrics

    var body: some View {
        Canvas { context, _ in
            let transform = CleatGlyph.transform(metrics)
            let parts = CleatGlyph.parts.map { ($0, $0.path.applying(transform)) }
            for (_, path) in parts {
                context.stroke(
                    path, with: .color(Palette.handleOutline),
                    style: StrokeStyle(lineWidth: metrics.outline * 2, lineCap: .round, lineJoin: .round))
            }
            for (part, path) in parts {
                let color = part.isRope ? Palette.handleRope : Palette.handleBody
                context.fill(path, with: .color(color), style: FillStyle(eoFill: part.isEvenOdd))
            }
        }
        .frame(width: metrics.depth, height: metrics.length + 2 * metrics.inset)
        .accessibilityHidden(true)
    }
}
