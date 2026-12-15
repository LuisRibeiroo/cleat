import AppKit
import SwiftUI

/// Hosts the floating Cleat and reads the pointer on it: hover, click and drag. SwiftUI's own
/// hover only reports while the app is active, which Cleat rarely is.
final class HandleHostingView: NSHostingView<QuickHandleView> {
    var onHover: (Bool) -> Void = { _ in }
    var onClick: () -> Void = {}
    /// The pointer moved while dragging; where it is is read from the system.
    var onDrag: () -> Void = {}
    var onDragEnd: () -> Void = {}

    private var isDragging = false
    private var travelled: CGFloat = 0

    /// A drag starts after this much movement; less is a click.
    private static let dragThreshold: CGFloat = 4

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }

    override func mouseEntered(with event: NSEvent) { onHover(true) }
    override func mouseExited(with event: NSEvent) { onHover(false) }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        isDragging = false
        travelled = 0
    }

    override func mouseDragged(with event: NSEvent) {
        travelled += abs(event.deltaX) + abs(event.deltaY)
        if !isDragging && travelled > Self.dragThreshold { isDragging = true }
        if isDragging { onDrag() }
    }

    override func mouseUp(with event: NSEvent) {
        if isDragging { onDragEnd() } else { onClick() }
        isDragging = false
    }
}
