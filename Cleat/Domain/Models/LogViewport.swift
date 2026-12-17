/// Which lines of a Log Buffer the viewer shows, kept up to date without rescanning
/// the whole buffer on every batch.
struct LogViewport {
    struct Filter: Equatable {
        var text = ""
        var minimumLevel: LogLevel?

        var isEmpty: Bool { text.isEmpty && minimumLevel == nil }

        func matches(_ line: LogLine) -> Bool {
            if let minimumLevel, (line.level ?? .debug) < minimumLevel { return false }
            return text.isEmpty || line.text.range(of: text, options: .caseInsensitive) != nil
        }
    }

    private(set) var filter = Filter()
    private var matches: [LogLine] = []
    private var unfiltered: ArraySlice<LogLine> = []
    private var lastSeen = -1

    var count: Int { filter.isEmpty ? unfiltered.count : matches.count }

    subscript(row: Int) -> LogLine {
        filter.isEmpty ? unfiltered[unfiltered.startIndex + row] : matches[row]
    }

    /// The row showing `id`, or the first one after it.
    func row(of id: Int) -> Int? {
        var low = 0
        var high = count
        while low < high {
            let middle = (low + high) / 2
            if self[middle].id < id { low = middle + 1 } else { high = middle }
        }
        return low < count ? low : nil
    }

    /// What turns the rows shown before an update into the ones shown after it.
    struct Change: Equatable {
        /// Rows gone from the top.
        var removed: Int
        /// Rows added at the bottom.
        var appended: Int
    }

    /// Returns `nil` when the filter changed, so every row may differ.
    @discardableResult
    mutating func update(from buffer: LogBuffer, filter newFilter: Filter) -> Change? {
        let oldCount = count
        let oldLast = oldCount > 0 ? self[oldCount - 1].id : nil
        let isSameFilter = newFilter == filter
        refresh(from: buffer, filter: newFilter)
        guard isSameFilter else { return nil }
        let kept = oldLast.map { row(of: $0 + 1) ?? count } ?? 0
        return Change(removed: oldCount - kept, appended: count - kept)
    }

    private mutating func refresh(from buffer: LogBuffer, filter newFilter: Filter) {
        if newFilter != filter {
            filter = newFilter
            matches = []
            lastSeen = -1
        }
        guard !filter.isEmpty else {
            unfiltered = buffer.lines
            return
        }
        unfiltered = []
        guard let first = buffer.lines.first?.id else {
            matches = []
            return
        }
        matches.removeFirst(matches.firstIndex { $0.id >= first } ?? matches.count)
        let unseen = buffer.lines.dropFirst(max(lastSeen + 1 - first, 0))
        matches.append(contentsOf: unseen.filter(filter.matches))
        lastSeen = buffer.lines.last?.id ?? lastSeen
    }
}
