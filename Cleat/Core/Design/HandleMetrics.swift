import CoreGraphics

/// Every size of the floating Cleat at one `HandleSize`. The drawing is made for a handle docked
/// to the right edge, with the cable running left; the other edges turn it.
struct HandleMetrics: Equatable {
    let scale: CGFloat

    init(size: HandleSize) {
        scale = CGFloat(size.scale)
    }

    static let large = HandleMetrics(size: .large)

    /// How long the Cleat is, along the edge.
    var length: CGFloat { 84 * scale }
    /// Room around the Cleat for its outline, so the edge of the drawing is never cut.
    var inset: CGFloat { max(3 * scale, 2) }
    var outline: CGFloat { max(2.5 * scale, 1.5) }
    /// Space between the Cleat and the panel, along the edge.
    var margin: CGFloat { 8 * scale }

    var dot: CGFloat { max(12 * scale, 8) }
    var cableThickness: CGFloat { max(6 * scale, 3.5) }
    /// Room past the tip of the cable for the dot's ring and the shadow.
    var tipMargin: CGFloat { 6 * scale }

    // The plug, along the cable: overmold, then collar at the tip.
    var overmold: CGSize { CGSize(width: 10 * scale, height: 12 * scale) }
    var collar: CGSize { CGSize(width: 4 * scale, height: 9 * scale) }
    var plugLength: CGFloat { overmold.width + collar.width }

    /// How far the Cleat reaches in from the edge: its height at this scale.
    var depth: CGFloat { CleatGlyph.bounds.height * length / CleatGlyph.bounds.width }

    /// How far the cable shows past the Cleat, status dot included, at rest and fully out.
    var cableRest: CGFloat { dot + 10 * scale + tipMargin }
    var cableReach: CGFloat { cableRest + plugLength + 36 * scale }

    /// The panel across the edge, at rest and with the cable out.
    var restExtent: CGFloat { depth + cableRest }
    var outExtent: CGFloat { depth + cableReach }
    /// The panel along the edge.
    var along: CGFloat { length + 2 * (inset + margin) }

    /// The panel's size at rest, or with the cable out, for a handle on `edge`.
    func size(on edge: DockEdge, extent: CGFloat) -> CGSize {
        edge.isVertical ? CGSize(width: extent, height: along) : CGSize(width: along, height: extent)
    }
}
