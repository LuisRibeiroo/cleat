import AppKit

/// Adds "Copy" (⌘C and the context menu) for the selected lines, marks the line under the pointer
/// and says when a resize ends.
final class LogNSTableView: NSTableView {
    var lineProvider: (Int) -> String? = { _ in nil }
    var onResizeEnd: () -> Void = {}
    /// The row under the pointer, or -1.
    private(set) var hoveredRow = -1
    private var isPointerInside = false
    private var hoverArea: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea { removeTrackingArea(hoverArea) }
        let area = NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(area)
        hoverArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        isPointerInside = true
        refreshHover()
    }

    override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        isPointerInside = true
        refreshHover()
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        isPointerInside = false
        refreshHover()
    }

    /// Also called when the lines move under a pointer that stays still.
    func refreshHover() {
        var hovered = -1
        if isPointerInside, let window {
            let point = convert(window.mouseLocationOutsideOfEventStream, from: nil)
            if visibleRect.contains(point) { hovered = row(at: point) }
        }
        hoveredRow = hovered
        enumerateAvailableRowViews { view, row in (view as? LogRowView)?.isHovered = row == hovered }
    }

    override func viewDidEndLiveResize() {
        super.viewDidEndLiveResize()
        onResizeEnd()
    }

    @objc func copy(_ sender: Any?) {
        let text = selectedRowIndexes.compactMap(lineProvider).joined(separator: "\n")
        guard !text.isEmpty else { return }
        ClipboardService.copy(text)
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let row = row(at: convert(event.locationInWindow, from: nil))
        if row >= 0, !selectedRowIndexes.contains(row) {
            selectRowIndexes([row], byExtendingSelection: false)
        }
        let menu = NSMenu()
        menu.addItem(withTitle: "Copy", action: #selector(copy(_:)), keyEquivalent: "")
        return menu
    }
}
