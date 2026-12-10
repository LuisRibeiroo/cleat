import Foundation

/// Turns chunks of bytes into lines. Decodes UTF-8 with replacement and strips the
/// terminal escape codes tools use for color.
struct LineSplitter {
    /// A line with no end is cut here, so it cannot grow without bound.
    private static let longestLine = 64 * 1024
    private static let newline = UInt8(ascii: "\n")

    private var pending = Data()

    mutating func add(_ data: Data) -> [String] {
        pending.append(data)
        var lines: [String] = []
        var start = pending.startIndex
        while let end = pending[start...].firstIndex(of: Self.newline) {
            lines.append(Self.text(pending[start..<end]))
            start = pending.index(after: end)
        }
        pending = Data(pending[start...])
        if pending.count > Self.longestLine {
            lines.append(Self.text(pending))
            pending = Data()
        }
        return lines
    }

    /// The last line, when the output did not end with a newline.
    mutating func finish() -> [String] {
        defer { pending = Data() }
        return pending.isEmpty ? [] : [Self.text(pending)]
    }

    private static func text(_ bytes: Data) -> String {
        var text = String(decoding: bytes, as: UTF8.self)
        if text.hasSuffix("\r") { text.removeLast() }
        guard text.contains("\u{1B}") else { return text }
        return text.replacing(/\u{1B}\[[0-9;?]*[A-Za-z]/, with: "")
    }
}
