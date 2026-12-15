import CoreGraphics

/// The edge of a display the floating Cleat is attached to.
enum DockEdge: String, Codable, CaseIterable, Sendable {
    case left, right, top, bottom

    /// On the left or right edge, the handle is tall and the cable runs sideways.
    var isVertical: Bool { self == .left || self == .right }
}

/// Where the floating Cleat sits on a display: an edge, and how far along it.
struct DockPlacement: Codable, Equatable, Sendable {
    var edge: DockEdge = .right
    /// Along the edge: from the top of the visible area on the left and right edges (0 is the
    /// top, 1 the bottom), from the left on the top and bottom ones.
    var fraction: Double = 0.5
}

enum HandleDocking {
    /// Where a handle dropped with its center at `point` attaches: the nearest edge, at the same
    /// place along it. `frame` is the display's visible area, in screen coordinates (y grows up).
    /// A tie between edges goes to the right, left, top, bottom, in that order.
    static func placement(droppedAt point: CGPoint, in frame: CGRect) -> DockPlacement {
        guard frame.width > 0, frame.height > 0 else { return DockPlacement() }
        let distances: [(DockEdge, CGFloat)] = [
            (.right, frame.maxX - point.x), (.left, point.x - frame.minX),
            (.top, frame.maxY - point.y), (.bottom, point.y - frame.minY),
        ]
        let edge = distances.min { $0.1 < $1.1 }?.0 ?? .right
        let along = edge.isVertical ? (frame.maxY - point.y) / frame.height : (point.x - frame.minX) / frame.width
        return DockPlacement(edge: edge, fraction: min(max(along, 0), 1))
    }

    /// The frame of a handle of `size` for `placement`: flush with the edge, and kept inside
    /// `frame` however large the fraction or small the display.
    static func frame(for placement: DockPlacement, size: CGSize, in frame: CGRect) -> CGRect {
        let fraction = min(max(placement.fraction, 0), 1)
        if placement.edge.isVertical {
            let x = placement.edge == .left ? frame.minX : frame.maxX - size.width
            let center = frame.maxY - fraction * frame.height
            let highest = max(frame.maxY - size.height, frame.minY)
            let y = min(max(center - size.height / 2, frame.minY), highest)
            return CGRect(x: x, y: y, width: size.width, height: size.height)
        }
        let y = placement.edge == .bottom ? frame.minY : frame.maxY - size.height
        let center = frame.minX + fraction * frame.width
        let rightmost = max(frame.maxX - size.width, frame.minX)
        let x = min(max(center - size.width / 2, frame.minX), rightmost)
        return CGRect(x: x, y: y, width: size.width, height: size.height)
    }

    /// `rest` grown inward to `extent` across the edge, keeping the side on the edge where it is.
    static func grown(_ rest: CGRect, edge: DockEdge, extent: CGFloat) -> CGRect {
        var frame = rest
        switch edge {
        case .right:
            frame.size.width = extent
            frame.origin.x = rest.maxX - extent
        case .left:
            frame.size.width = extent
        case .top:
            frame.size.height = extent
            frame.origin.y = rest.maxY - extent
        case .bottom:
            frame.size.height = extent
        }
        return frame
    }

    /// Where a menu of `size` opens: on the inner side of the handle at `rest`, `gap` away,
    /// centered on it and kept inside `visible`.
    static func menuFrame(anchoredTo rest: CGRect, edge: DockEdge, size: CGSize, gap: CGFloat, in visible: CGRect) -> CGRect {
        var origin = CGPoint(x: rest.midX - size.width / 2, y: rest.midY - size.height / 2)
        switch edge {
        case .right: origin.x = rest.minX - gap - size.width
        case .left: origin.x = rest.maxX + gap
        case .top: origin.y = rest.minY - gap - size.height
        case .bottom: origin.y = rest.maxY + gap
        }
        origin.x = min(max(origin.x, visible.minX), max(visible.maxX - size.width, visible.minX))
        origin.y = min(max(origin.y, visible.minY), max(visible.maxY - size.height, visible.minY))
        return CGRect(origin: origin, size: size)
    }
}
