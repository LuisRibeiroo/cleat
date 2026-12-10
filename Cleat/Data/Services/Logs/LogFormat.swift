import Foundation

/// How the lines of a Log Source are read.
enum LogFormat: Sendable {
    /// A program's own output. Only the `error:` and `warning:` of build tools are marked.
    case plain
    /// `adb logcat -v threadtime`.
    case logcat
    /// `log stream --style ndjson`.
    case ndjson
    /// A saved Log File, which may hold logcat lines among others.
    case file

    /// Whether lines carry levels that are worth filtering by.
    var providesLevels: Bool { self != .plain }

    /// `nil` drops the line.
    func parse(_ line: String) -> ParsedLine? {
        switch self {
        case .plain: ParsedLine(text: line, level: Self.plainLevel(line))
        // A Run's build output shares the stream with its logcat.
        case .logcat: ParsedLine(text: line, level: Self.logcatLevel(line) ?? Self.plainLevel(line))
        case .ndjson: Self.unifiedLog(line)
        case .file:
            ParsedLine(
                text: line,
                level: line.prefixMatch(of: /\d\d-\d\d\s/) == nil
                    ? Self.plainLevel(line) : Self.logcatLevel(line))
        }
    }

    private struct Entry: Decodable {
        var timestamp: String?
        var processImagePath: String?
        var messageType: String?
        var eventMessage: String?
    }

    /// One row per entry, as `HH:MM:SS.mmm Process: message`. Text that is not an entry, such
    /// as the tool's own notices, is kept as it is.
    private static func unifiedLog(_ line: String) -> ParsedLine? {
        guard line.hasPrefix("{"), let entry = try? JSONDecoder().decode(Entry.self, from: Data(line.utf8))
        else { return ParsedLine(text: line, level: nil) }
        guard let message = entry.eventMessage, !message.isEmpty else { return nil }
        let time = entry.timestamp.map { String($0.dropFirst(11).prefix(12)) }
        let process = entry.processImagePath.map { ($0 as NSString).lastPathComponent }
        let prefix = [time, process.map { "\($0):" }].compactMap { $0 }.joined(separator: " ")
        let text = "\(prefix) \(message.replacing("\n", with: " ⏎ "))".trimmed
        let level: LogLevel = switch entry.messageType {
        case "Error", "Fault": .error
        case "Debug": .debug
        default: .info
        }
        return ParsedLine(text: text, level: level)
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
