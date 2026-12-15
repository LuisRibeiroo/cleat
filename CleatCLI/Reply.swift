import Foundation

/// The one line the app answers with, kept as it came so `--json` can print it unchanged.
struct Reply {
    let line: Data
    let object: [String: Any]

    init?(line: Data) {
        guard let object = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any] else { return nil }
        self.line = line
        self.object = object
    }

    var isOK: Bool { object["ok"] as? Bool ?? false }
    var data: [String: Any]? { object["data"] as? [String: Any] }
    var error: [String: Any]? { object["error"] as? [String: Any] }
    var handoff: [String: Any]? { object["handoff"] as? [String: Any] }

    /// The app sends the exit code, so the table lives in one place.
    var exit: Int32 {
        if let code = object["exit"] as? Int { return Int32(code) }
        return isOK ? 0 : 1
    }
}
