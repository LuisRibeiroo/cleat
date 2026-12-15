import CoreGraphics

/// Keeps the pointer off the outer edges of the displays while the floating Cleat is dragged.
/// At an edge macOS reveals the Dock, or fires a hot corner, and a floating icon must never
/// trigger either. A side shared with another display is left alone, so the handle can still be
/// dragged across.
enum PointerGuard {
    /// How far from an outer edge the pointer is held. The Dock reacts only at the very edge.
    static let margin: CGFloat = 4

    /// Where `point` is moved to, or `nil` if it needs no move. `screens` are the display frames
    /// in one coordinate space; the sides are checked one by one, so a corner moves on both.
    static func safePoint(for point: CGPoint, screens: [CGRect], margin: CGFloat = margin) -> CGPoint? {
        guard let screen = screens.first(where: { $0.insetBy(dx: -1, dy: -1).contains(point) }) else { return nil }
        var safe = point
        // The probe is a point just past the side: on another display, the side is shared.
        func isOuter(_ probe: CGPoint) -> Bool { !screens.contains { $0.contains(probe) } }
        if point.x < screen.minX + margin, isOuter(CGPoint(x: screen.minX - 1, y: point.y)) {
            safe.x = screen.minX + margin
        }
        if point.x > screen.maxX - margin, isOuter(CGPoint(x: screen.maxX + 1, y: point.y)) {
            safe.x = screen.maxX - margin
        }
        if point.y < screen.minY + margin, isOuter(CGPoint(x: point.x, y: screen.minY - 1)) {
            safe.y = screen.minY + margin
        }
        if point.y > screen.maxY - margin, isOuter(CGPoint(x: point.x, y: screen.maxY + 1)) {
            safe.y = screen.maxY - margin
        }
        return safe == point ? nil : safe
    }
}
