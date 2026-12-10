import AppKit

@MainActor
final class LogTableCoordinator: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    private static let cellID = NSUserInterfaceItemIdentifier("line")

    var onFollowChange: (Bool) -> Void = { _ in }
    private let table = LogNSTableView()
    private let scroll = NSScrollView()
    private var viewport = LogViewport()
    private var shown: (stream: LogStream.ID, revision: Int)?
    private var isFollowing = true

    func makeScrollView() -> NSScrollView {
        let column = NSTableColumn(identifier: Self.cellID)
        column.resizingMask = .autoresizingMask
        table.addTableColumn(column)
        table.headerView = nil
        table.rowHeight = LogLineCell.rowHeight
        table.intercellSpacing = .zero
        table.allowsMultipleSelection = true
        table.style = .plain
        table.dataSource = self
        table.delegate = self
        table.lineProvider = { [weak self] row in self?.viewport[row].text }
        table.setAccessibilityLabel("Log lines")
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        NotificationCenter.default.addObserver(
            self, selector: #selector(userScrolled), name: NSScrollView.didLiveScrollNotification, object: scroll)
        return scroll
    }

    @objc private func userScrolled() {
        let atEnd = table.rows(in: table.visibleRect).upperBound >= viewport.count
        guard atEnd != isFollowing else { return }
        isFollowing = atEnd
        onFollowChange(atEnd)
    }

    func update(stream: LogStream, revision: Int, filter: LogViewport.Filter, follow: Bool) {
        let isNewStream = shown?.stream != stream.id
        let changed = isNewStream || shown?.revision != revision || viewport.filter != filter
        let resumed = follow && !isFollowing
        isFollowing = follow
        if isNewStream { viewport = LogViewport() }
        if changed {
            reload(stream, filter: filter, keepingPosition: !follow && !isNewStream)
            shown = (stream.id, revision)
        }
        if follow, changed || resumed, viewport.count > 0 {
            table.scrollRowToVisible(viewport.count - 1)
        }
    }

    /// Reloads while keeping the selection and, when paused, the line at the top.
    private func reload(_ stream: LogStream, filter: LogViewport.Filter, keepingPosition: Bool) {
        let selected = table.selectedRowIndexes.filter { $0 < viewport.count }.map { viewport[$0].id }
        let top = table.rows(in: table.visibleRect).location
        let anchor = keepingPosition && top < viewport.count ? viewport[top].id : nil
        viewport.update(from: stream.buffer, filter: filter)
        table.reloadData()
        if !selected.isEmpty {
            let rows = selected.compactMap { id in viewport.row(of: id).flatMap { viewport[$0].id == id ? $0 : nil } }
            table.selectRowIndexes(IndexSet(rows), byExtendingSelection: false)
        }
        if let anchor, let row = viewport.row(of: anchor) {
            table.scroll(NSPoint(x: 0, y: table.rect(ofRow: row).minY))
        }
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        viewport.count
    }

    func tableView(_ tableView: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
        guard row < viewport.count else { return nil }
        let cell = tableView.makeView(withIdentifier: Self.cellID, owner: nil) as? LogLineCell
            ?? LogLineCell(identifier: Self.cellID)
        cell.show(viewport[row])
        return cell
    }
}
