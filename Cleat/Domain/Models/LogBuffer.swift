/// The in-memory, size-capped store of one Log Stream's most recent lines (FR-20).
struct LogBuffer {
    /// What a line costs beyond its text, so that many tiny lines still count.
    static let lineOverhead = 48

    private var storage: [LogLine] = []
    private var start = 0
    private var nextID = 0
    private(set) var byteCount = 0
    /// Lines discarded to stay under the cap, since the last `clear`.
    private(set) var droppedCount = 0
    var capacity: Int {
        didSet { trim() }
    }

    init(capacity: Int) {
        self.capacity = max(capacity, 0)
    }

    var lines: ArraySlice<LogLine> { storage[start...] }

    mutating func append(_ parsed: [ParsedLine]) {
        for line in parsed {
            storage.append(LogLine(id: nextID, text: line.text, level: line.level))
            byteCount += Self.cost(line.text)
            nextID += 1
        }
        trim()
    }

    mutating func clear() {
        storage = []
        start = 0
        byteCount = 0
        droppedCount = 0
    }

    private static func cost(_ text: String) -> Int {
        text.utf8.count + lineOverhead
    }

    private mutating func trim() {
        while byteCount > capacity, start < storage.count {
            byteCount -= Self.cost(storage[start].text)
            start += 1
            droppedCount += 1
        }
        // Compacting only once half is dead keeps removal cheap on average.
        if start > storage.count / 2 {
            storage.removeFirst(start)
            start = 0
        }
    }
}
