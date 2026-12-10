import Foundation

/// How the lines of a Log Source are read.
enum LogFormat: Sendable {
    /// A program's own output. Only the `error:` and `warning:` of build tools are marked.
    case plain
    /// `adb logcat -v threadtime`.
    case logcat

    /// Whether lines carry levels that are worth filtering by.
    var providesLevels: Bool { self != .plain }

    /// `nil` drops the line.
    func parse(_ line: String) -> ParsedLine? {
        switch self {
        case .plain: ParsedLine(text: line, level: Self.plainLevel(line))
        // A Run's build output shares the stream with its logcat.
        case .logcat: ParsedLine(text: line, level: Self.logcatLevel(line) ?? Self.plainLevel(line))
        }
    }

    private static func plainLevel(_ line: String) -> LogLevel? {
        if line.contains("error:") { return .error }
        if line.contains("warning:") { return .warning }
        return nil
    }

    /// `MM-DD HH:MM:SS.mmm  PID  TID L TAG: message`
    private static func logcatLevel(_ line: String) -> LogLevel? {
        let fields = line.split(separator: " ", maxSplits: 5, omittingEmptySubsequences: true)
        guard fields.count >= 5 else { return nil }
        switch fields[4] {
        case "E", "F": return .error
        case "W": return .warning
        case "I": return .info
        case "D", "V": return .debug
        default: return nil
        }
    }
}
