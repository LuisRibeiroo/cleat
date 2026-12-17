import AppKit

@MainActor
final class LogTableCoordinator: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    private static let cellID = NSUserInterfaceItemIdentifier("line")

    var onFollowChange: (Bool) -> Void = { _ in }
    private let table = LogNSTableView()
    private let column = NSTableColumn(identifier: cellID)
    private let scroll = NSScrollView()
    private var viewport = LogViewport()
    private var metrics = LogLineMetrics(display: LogDisplay())
    private var shown: (stream: LogStream.ID, revision: Int)?
    private var isFollowing = true
    /// The characters per row the current heights were computed for.
    private var wrapColumns = 0
    /// Only the rows on screen were measured again, during a resize.
    private var hasStaleHeights = false

    func makeScrollView() -> NSScrollView {
        column.resizingMask = .autoresizingMask
        table.addTableColumn(column)
        table.headerView = nil
        table.intercellSpacing = .zero
        table.allowsMultipleSelection = true
        table.style = .plain
        table.dataSource = self
        table.delegate = self
        table.lineProvider = { [weak self] row in self?.viewport[row].text }
        table.onResizeEnd = { [weak self] in self?.rewrap() }
        table.setAccessibilityLabel("Log lines")
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        NotificationCenter.default.addObserver(
            self, selector: #selector(userScrolled), name: NSScrollView.didLiveScrollNotification, object: scroll)
        scroll.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(
            self, selector: #selector(linesMoved), name: NSView.boundsDidChangeNotification, object: scroll.contentView)
        return scroll
    }

    @objc private func linesMoved() {
        table.refreshHover()
    }

    @objc private func userScrolled() {
        let atEnd = table.rows(in: table.visibleRect).upperBound >= viewport.count
        guard atEnd != isFollowing else { return }
        isFollowing = atEnd
        onFollowChange(atEnd)
    }

    func update(stream: LogStream, revision: Int, filter: LogViewport.Filter, display: LogDisplay, follow: Bool) {
        let isNewStream = shown?.stream != stream.id
        let restyled = metrics.display != display
        let changed = isNewStream || restyled || shown?.revision != revision || viewport.filter != filter
        let resumed = follow && !isFollowing
        isFollowing = follow
        if isNewStream { viewport = LogViewport() }
        if restyled { metrics = LogLineMetrics(display: display) }
        if changed {
            reload(stream, filter: filter, everyRow: isNewStream || restyled, keepingPosition: !follow && !isNewStream)
            shown = (stream.id, revision)
        }
        if follow, changed || resumed { scrollToEnd() }
        if changed { table.refreshHover() }
    }

    /// Reloads while keeping the selection and, when paused, the line at the top.
    private func reload(_ stream: LogStream, filter: LogViewport.Filter, everyRow: Bool, keepingPosition: Bool) {
        let top = table.rows(in: table.visibleRect).location
        let anchor = keepingPosition && top < viewport.count ? viewport[top].id : nil
        let selected = table.selectedRowIndexes.filter { $0 < viewport.count }.map { viewport[$0].id }
        let oldCount = viewport.count
        let change = viewport.update(from: stream.buffer, filter: filter)
        if let change, !everyRow {
            // Only the new rows are measured, and the table moves the selection itself.
            apply(change, oldCount: oldCount)
        } else {
            reloadEveryRow(selecting: selected)
        }
        if let anchor, let row = viewport.row(of: anchor) {
            table.scroll(NSPoint(x: 0, y: table.rect(ofRow: row).minY))
        }
    }

    private func apply(_ change: LogViewport.Change, oldCount: Int) {
        guard change.removed > 0 || change.appended > 0 else { return }
        let kept = oldCount - change.removed
        table.beginUpdates()
        table.removeRows(at: IndexSet(integersIn: 0..<change.removed), withAnimation: [])
        table.insertRows(at: IndexSet(integersIn: kept..<(kept + change.appended)), withAnimation: [])
        table.endUpdates()
    }

    private func reloadEveryRow(selecting selected: [Int]) {
        wrapColumns = metrics.columns(in: column.width)
        table.rowHeight = metrics.rowHeight
        table.reloadData()
        guard !selected.isEmpty else { return }
        let rows = selected.compactMap { id in viewport.row(of: id).flatMap { viewport[$0].id == id ? $0 : nil } }
        table.selectRowIndexes(IndexSet(rows), byExtendingSelection: false)
    }

    private func scrollToEnd() {
        guard viewport.count > 0 else { return }
        table.scrollRowToVisible(viewport.count - 1)
    }

    func tableViewColumnDidResize(_ notification: Notification) {
        rewrap()
    }

    /// A narrower or wider view wraps lines at another character. While the user is still
    /// dragging, only the rows on screen follow: measuring a full Log Buffer takes too long.
    private func rewrap() {
        let columns = metrics.columns(in: column.width)
        guard metrics.display.wrapsLines, columns != wrapColumns || hasStaleHeights else { return }
        hasStaleHeights = table.inLiveResize
        if table.inLiveResize {
            measureAgain(Range(table.rows(in: table.visibleRect)) ?? 0..<0)
        } else {
            wrapColumns = columns
            measureAgain(0..<viewport.count)
        }
        if isFollowing { scrollToEnd() }
    }

    private func measureAgain(_ rows: Range<Int>) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0
            table.noteHeightOfRows(withIndexesChanged: IndexSet(integersIn: rows))
        }
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        viewport.count
    }

    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        guard row < viewport.count else { return metrics.rowHeight }
        return metrics.height(of: viewport[row], in: column.width)
    }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        let view = LogRowView()
        view.isHovered = row == table.hoveredRow
        return view
    }

    func tableView(_ tableView: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
        guard row < viewport.count else { return nil }
        let cell = tableView.makeView(withIdentifier: Self.cellID, owner: nil) as? LogLineCell
            ?? LogLineCell(identifier: Self.cellID)
        cell.show(viewport[row], metrics: metrics)
        return cell
    }
}
