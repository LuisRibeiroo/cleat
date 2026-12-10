enum LogLevel: Int, Comparable, CaseIterable, Sendable {
    case debug, info, warning, error

    static func < (first: LogLevel, second: LogLevel) -> Bool {
        first.rawValue < second.rawValue
    }
}

/// A line before it has a place in a Log Buffer.
struct ParsedLine: Equatable, Sendable {
    var text: String
    var level: LogLevel?
}

struct LogLine: Identifiable, Equatable, Sendable {
    /// Position in the Log Stream; consecutive inside a Log Buffer.
    var id: Int
    var text: String
    var level: LogLevel?
}
