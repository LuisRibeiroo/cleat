import SwiftUI

/// The flat Cleat of `assets/statusbar-icon-a.svg`, without its rope, as paths in a 136 x 88 box.
/// The base is the bottom edge.
enum CleatGlyph {
    static let width: CGFloat = 136
    static let height: CGFloat = 88

    struct Part {
        let path: Path
        let isEvenOdd: Bool
        /// The loops of rope over the body, drawn in their own color.
        var isRope = false
    }

    static let parts: [Part] = [
        Part(path: Path(svg: "M7.2 5.9C18 5.9 41 8.5 57.6 10.6L43.8 24.4c-2.2 2.2-5.6 2.1-7.6.6-9.7-3.2-21.7-7.2-29.4-9.8-5.2-1.8-5-9.3.4-9.3m121.6 0C118 5.9 95 8.5 78.4 10.6l13.8 13.8c2.2 2.2 5.6 2.1 7.6.6 9.7-3.2 21.7-7.2 29.4-9.8 5.2-1.8 5-9.3-.4-9.3"), isEvenOdd: false),
        Part(path: Path(svg: "m68 17.6 16.5 16c3.7.8 6.7 2 8.3 4.4 1 1.5 2.2 2.6 4.7 2.6h8.1c2.6 0 4.2 1.2 5.3 3.5l4 8.7c1.2 2.6-.5 5.5-3.5 5.5H24.6c-3 0-4.7-2.9-3.5-5.5l4-8.7c1.1-2.3 2.7-3.5 5.3-3.5h8.1c2.5 0 3.7-1.1 4.7-2.6 1.6-2.4 4.6-3.6 8.3-4.4Zm-5 10.8c-3.2 0-5.4 2.2-5.4 5.4v3.8c0 3.2 2.2 5.4 5.4 5.4h10c3.2 0 5.4-2.2 5.4-5.4v-3.8c0-3.2-2.2-5.4-5.4-5.4ZM32.5 47.7c-2.4 0-3.8 1.2-3.8 2.7s1.4 2.7 3.8 2.7 3.8-1.2 3.8-2.7-1.4-2.7-3.8-2.7m71 0c-2.4 0-3.8 1.2-3.8 2.7s1.4 2.7 3.8 2.7 3.8-1.2 3.8-2.7-1.4-2.7-3.8-2.7"), isEvenOdd: true),
        Part(path: Path(svg: "M43.8 6.4C48 1.2 57.5-.2 65.5 4.8c7.5 4.7 18 15.7 23.7 21 3.8 3.6 9 2.7 10.8-1.8l3.2-1.2c1.4 5.8-1.2 10.6-6.4 11-4.6.4-9-2-12.8-5.6-5.8-5.4-14.5-14.7-21.5-19.7-5.5-4-11.3-4-13.7-2.1-1.4 1.1-5.6.8-5 0"), isEvenOdd: false, isRope: true),
        Part(path: Path(svg: "M92.2 6.4C88 1.2 78.5-.2 70.5 4.8c-7.5 4.7-18 15.7-23.7 21-3.8 3.6-9 2.7-10.8-1.8l-3.2-1.2c-1.4 5.8 1.2 10.6 6.4 11 4.6.4 9-2 12.8-5.6 5.8-5.4 14.5-14.7 21.5-19.7 5.5-4 11.3-4 13.7-2.1 1.4 1.1 5.6.8 5 0"), isEvenOdd: false, isRope: true),
    ]

    /// The box the drawing really fills; the viewBox of the SVG is taller than the Cleat.
    static let bounds: CGRect = parts.dropFirst().reduce(parts[0].path.boundingRect) {
        $0.union($1.path.boundingRect)
    }

    /// Maps the glyph into the canonical handle: a `depth` x (`length` + 2 `inset`) box, with the
    /// base against the right edge, the glyph turned a quarter counter-clockwise. Other edges
    /// turn the whole handle.
    static func transform(_ metrics: HandleMetrics) -> CGAffineTransform {
        let s = metrics.length / bounds.width
        return CGAffineTransform(
            a: 0, b: -s, c: s, d: 0, tx: -s * bounds.minY, ty: metrics.inset + metrics.length + s * bounds.minX)
    }
}
