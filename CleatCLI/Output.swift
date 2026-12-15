import Foundation

/// What goes to the terminal. The data goes to stdout; messages for the user go to stderr, so a
/// caller can read the first without filtering the second.
enum Output {
    static func print(_ reply: Reply, json: Bool, render: ([String: Any]) -> String) {
        if json {
            write(String(decoding: reply.line, as: UTF8.self), to: .standardOutput)
            return
        }
        if let data = reply.data { write(render(data), to: .standardOutput) }
        for note in reply.data?["notes"] as? [String] ?? [] { write(note, to: .standardError) }
        if let error = reply.error { write(errorText(error), to: .standardError) }
        if let handoff = reply.handoff { write(handoffText(handoff), to: .standardError) }
    }

    /// One record of a stream. As ndjson each is the app's object, unchanged; as text a line is its
    /// text on stdout, and the end of the Run is a note on stderr.
    static func printStreamed(_ reply: Reply, ndjson: Bool) {
        if ndjson {
            write(String(decoding: reply.line, as: UTF8.self), to: .standardOutput)
            return
        }
        let event = reply.data?["event"] as? String
        if event == "line" {
            write(reply.data?["text"] as? String ?? "", to: .standardOutput)
        } else if event == "run-ended", let run = reply.data?["run"] as? [String: Any] {
            write("run-ended: \(run["state"] as? String ?? "") (exit \(reply.exit))", to: .standardError)
        }
        if let error = reply.error { write(errorText(error), to: .standardError) }
    }

    static func print(error: ConnectionError, json: Bool) {
        if json {
            let object: [String: Any] = [
                "ok": false, "exit": 3, "error": ["code": "unreachable", "message": error.message],
            ]
            let data = (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])) ?? Data()
            write(String(decoding: data, as: UTF8.self), to: .standardOutput)
        } else {
            write("error: \(error.message)", to: .standardError)
        }
    }

    static func errorText(_ error: [String: Any]) -> String {
        var text = "error: \(error["message"] as? String ?? "failed")"
        if let next = error["next"] as? String { text += "\n  next: \(next)" }
        return text
    }

    /// The first line starts with `NEEDS USER:`, so an agent can tell a handoff at a glance.
    static func handoffText(_ handoff: [String: Any]) -> String {
        var text = "NEEDS USER: \(handoff["why"] as? String ?? "only the Cleat window can do the next step")"
        for (label, key) in [("where", "where"), ("then", "then"), ("open", "open")] {
            if let value = handoff[key] as? String { text += "\n  \(label): \(value)" }
        }
        return text
    }

    /// Empty text prints nothing, so a command with no data leaves no blank line.
    private static func write(_ text: String, to handle: FileHandle) {
        guard !text.isEmpty else { return }
        handle.write(Data((text.hasSuffix("\n") ? text : text + "\n").utf8))
    }
}
