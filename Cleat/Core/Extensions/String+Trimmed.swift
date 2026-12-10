import Foundation

extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Lines without their terminators; handles `\n` and `\r\n`.
    var lines: [String] {
        split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init)
    }

    var firstNonEmptyLine: String? {
        lines.lazy.map(\.trimmed).first { !$0.isEmpty }
    }
}
