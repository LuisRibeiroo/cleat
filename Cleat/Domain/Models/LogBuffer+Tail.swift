extension LogBuffer {
    /// The last `count` lines that have something to read, oldest first. Blank lines are skipped,
    /// since a preview of a few lines has no room for them.
    func tail(_ count: Int) -> [LogLine] {
        guard count > 0 else { return [] }
        var found: [LogLine] = []
        for line in lines.reversed() {
            if line.text.allSatisfy(\.isWhitespace) { continue }
            found.append(line)
            if found.count == count { break }
        }
        return found.reversed()
    }
}
