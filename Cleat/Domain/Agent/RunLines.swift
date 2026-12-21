import Foundation

/// A line of a context file that runs the app or reads its logs without Cleat.
struct RunLine: Equatable, Sendable {
    var file: String
    var line: Int
    var text: String
}

/// Finds them, so they can be pointed out. Cleat never rewrites someone's prose.
enum RunLines {
    static let limit = 50
    private static let pattern =
        #"flutter (run|attach|logs)\b|\bxcodebuild\b|gradlew\S*\s.*(install|run)|\badb\b.*\b(logcat|install)\b|simctl (launch|install|spawn)|devicectl"#

    static func find(in files: [ContextFile]) -> [RunLine] {
        guard let expression = try? Regex(pattern) else { return [] }
        var found: [RunLine] = []
        for file in files {
            var isInBlock = false
            for (index, line) in MarkedBlock.lines(of: file.contents ?? "").enumerated() {
                if line.trimmed == MarkedBlock.start { isInBlock = true }
                if line.trimmed == MarkedBlock.end { isInBlock = false }
                guard !isInBlock, line.contains(expression) else { continue }
                found.append(RunLine(file: file.path, line: index + 1, text: line.trimmed))
                if found.count == limit { return found }
            }
        }
        return found
    }
}
