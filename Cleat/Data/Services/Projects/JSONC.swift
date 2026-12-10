import Foundation

/// JSON with comments and trailing commas, as editors write `.vscode/*.json`.
enum JSONC {
    static func object(from text: String) -> Any? {
        let cleaned = removingTrailingCommas(from: removingComments(from: text))
        return try? JSONSerialization.jsonObject(with: Data(cleaned.utf8), options: [.fragmentsAllowed])
    }

    static func dictionary(atPath path: String) -> [String: Any]? {
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { return nil }
        return object(from: text) as? [String: Any]
    }

    private static func removingComments(from text: String) -> String {
        enum State { case code, string, escape, line, block }
        var state = State.code
        var result = String.UnicodeScalarView()
        var previous: Unicode.Scalar = " "
        for scalar in text.unicodeScalars {
            switch state {
            case .code:
                if previous == "/" && (scalar == "/" || scalar == "*") {
                    result.removeLast()
                    state = scalar == "/" ? .line : .block
                    previous = " "
                    continue
                }
                if scalar == "\"" { state = .string }
                result.append(scalar)
            case .string:
                if scalar == "\\" { state = .escape } else if scalar == "\"" { state = .code }
                result.append(scalar)
            case .escape:
                state = .string
                result.append(scalar)
            case .line:
                guard scalar == "\n" || scalar == "\r" else { continue }
                state = .code
                result.append(scalar)
            case .block:
                if previous == "*" && scalar == "/" {
                    state = .code
                    previous = " "
                    result.append(" ")
                    continue
                }
            }
            previous = scalar
        }
        return String(result)
    }

    private static func removingTrailingCommas(from text: String) -> String {
        var result: [Unicode.Scalar] = []
        var pendingComma: Int?
        var inString = false
        var escaped = false
        for scalar in text.unicodeScalars {
            if inString {
                if escaped { escaped = false } else if scalar == "\\" { escaped = true } else if scalar == "\"" { inString = false }
            } else if scalar == "," {
                pendingComma = result.count
            } else if scalar == "}" || scalar == "]" {
                if let index = pendingComma { result.remove(at: index) }
                pendingComma = nil
            } else if !scalar.properties.isWhitespace {
                pendingComma = nil
                inString = scalar == "\""
            }
            result.append(scalar)
        }
        return String(String.UnicodeScalarView(result))
    }
}
