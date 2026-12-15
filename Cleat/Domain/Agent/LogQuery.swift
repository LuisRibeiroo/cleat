import Foundation

/// What `cleat logs` keeps of a Log Stream: lines at or above a level, and lines that match a regex.
struct LogQuery {
    let minimumLevel: LogLevel?
    private let expression: NSRegularExpression?

    /// An unknown level or a regex that does not compile is a usage error that names the way out.
    static func make(level: String?, grep: String?) -> Result<LogQuery, AgentError> {
        var minimum: LogLevel?
        if let level {
            guard let parsed = Self.level(named: level) else {
                return .failure(.usage("Level is debug, info, warning or error.", next: "cleat logs --level error"))
            }
            minimum = parsed
        }
        var expression: NSRegularExpression?
        if let grep {
            do {
                expression = try NSRegularExpression(pattern: grep)
            } catch {
                return .failure(.usage("“\(grep)” is not a valid regular expression.", next: "cleat logs --grep 'Reloaded|Error'"))
            }
        }
        return .success(LogQuery(minimumLevel: minimum, expression: expression))
    }

    private init(minimumLevel: LogLevel?, expression: NSRegularExpression?) {
        self.minimumLevel = minimumLevel
        self.expression = expression
    }

    static func level(named name: String) -> LogLevel? {
        switch name.lowercased() {
        case "debug": .debug
        case "info": .info
        case "warning", "warn": .warning
        case "error": .error
        default: nil
        }
    }

    func matches(_ line: LogLine) -> Bool {
        if let minimumLevel {
            guard let level = line.level, level >= minimumLevel else { return false }
        }
        guard let expression else { return true }
        return expression.firstMatch(in: line.text, range: NSRange(line.text.startIndex..., in: line.text)) != nil
    }

    /// The last `count` lines that match, oldest first. Zero or less is none.
    func last(_ count: Int, of lines: ArraySlice<LogLine>) -> [LogLine] {
        guard count > 0 else { return [] }
        var found: [LogLine] = []
        for line in lines.reversed() where matches(line) {
            found.append(line)
            if found.count == count { break }
        }
        return found.reversed()
    }

    /// The lines that match and come after `id`: what a stream sends next.
    func after(_ id: Int, in lines: ArraySlice<LogLine>) -> [LogLine] {
        var found: [LogLine] = []
        for line in lines.reversed() {
            if line.id <= id { break }
            if matches(line) { found.append(line) }
        }
        return found.reversed()
    }
}

extension RunState {
    /// The result of a Run as an exit code: 0 when it ended by itself with 0 or was stopped on request.
    var agentExit: Int {
        switch self {
        case .starting, .running: 0
        case let .stopped(code): (code ?? 0) == 0 ? 0 : 1
        case .failed: 1
        }
    }
}
