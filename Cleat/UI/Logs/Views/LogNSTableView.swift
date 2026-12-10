import AppKit

/// Adds "Copy" (⌘C and the context menu) for the selected lines.
final class LogNSTableView: NSTableView {
    var lineProvider: (Int) -> String? = { _ in nil }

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
