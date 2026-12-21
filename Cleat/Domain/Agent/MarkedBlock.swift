import Foundation

/// The part of a context file that is Cleat's: the lines between two marker lines. A marker counts
/// only when it is alone on its line, so prose that mentions one is left alone.
enum MarkedBlock {
    static let start = "<!-- cleat:start -->"
    static let end = "<!-- cleat:end -->"

    static func wrap(_ body: String) -> String {
        "\(start)\n\(body)\n\(end)"
    }

    /// The indexes of the marker lines, `nil` when there are none.
    static func markers(in lines: [String], file: String) throws(SetupError) -> ClosedRange<Int>? {
        let starts = lines.indices.filter { lines[$0].trimmed == start }
        let ends = lines.indices.filter { lines[$0].trimmed == end }
        if starts.isEmpty && ends.isEmpty { return nil }
        guard starts.count == 1, ends.count == 1, starts[0] < ends[0] else {
            let line = (starts + ends).min()! + 1
            throw SetupError(message: "\(file):\(line): the Cleat markers are broken. Keep one \(start) followed by one \(end).")
        }
        return starts[0]...ends[0]
    }

    static func body(in text: String, file: String) throws(SetupError) -> String? {
        let lines = lines(of: text)
        guard let range = try markers(in: lines, file: file) else { return nil }
        return lines[(range.lowerBound + 1)..<range.upperBound].joined(separator: "\n")
    }

    /// The block at the end, one blank line after what was there.
    static func appending(_ body: String, to text: String) -> String {
        let newline = newline(of: text)
        let block = wrap(body).replacingOccurrences(of: "\n", with: newline) + newline
        guard !text.trimmed.isEmpty else { return block }
        var kept = text
        while !kept.hasSuffix(newline + newline) { kept += newline }
        return kept + block
    }

    static func replacing(_ body: String, in text: String, file: String) throws(SetupError) -> String {
        var lines = lines(of: text)
        guard let range = try markers(in: lines, file: file) else { return appending(body, to: text) }
        lines.replaceSubrange((range.lowerBound + 1)..<range.upperBound, with: body.components(separatedBy: "\n"))
        return lines.joined(separator: newline(of: text))
    }

    static func lines(of text: String) -> [String] {
        text.components(separatedBy: newline(of: text))
    }

    private static func newline(of text: String) -> String {
        text.contains("\r\n") ? "\r\n" : "\n"
    }
}
