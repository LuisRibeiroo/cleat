import Foundation

/// The arguments of a request, read with the defaults the commands share. An empty string is no
/// value, so `--project ""` is the same as leaving it out.
struct AgentArguments: Sendable {
    let values: [String: JSONValue]

    init(_ values: [String: JSONValue] = [:]) {
        self.values = values
    }

    func string(_ key: String) -> String? {
        guard let text = values[key]?.string?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
        return text
    }

    func bool(_ key: String) -> Bool {
        values[key]?.bool ?? false
    }

    func int(_ key: String) -> Int? {
        values[key]?.int
    }

    /// The folder the command was run from, which names the Project when none is given.
    var workingFolder: String? { string("cwd") }
}
