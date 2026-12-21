import Foundation

/// The plain-text form of each answer. `--json` prints the answer as the app sent it instead.
enum Render {
    static func projects(_ data: [String: Any]) -> String {
        let rows = (data["projects"] as? [[String: Any]] ?? []).map {
            [text($0["name"]), list($0["stacks"]), text($0["path"])]
        }
        return rows.isEmpty ? "No Projects yet. Add one with: cleat projects add <folder>" : table(["PROJECT", "STACKS", "PATH"], rows)
    }

    static func projectAdded(_ data: [String: Any]) -> String {
        let project = data["project"] as? [String: Any] ?? [:]
        let verb = data["added"] as? Bool == true ? "Added" : "Already added"
        return "\(verb) \(text(project["name"])) (\(list(project["stacks"]))) at \(text(project["path"]))"
    }

    static func configs(_ data: [String: Any]) -> String {
        let rows = (data["configs"] as? [[String: Any]] ?? []).map { config in
            [
                text(config["name"]), text(config["kind"]), text(config["mode"], empty: "-"),
                config["needsDevice"] as? Bool == true ? "yes" : "no",
                config["runnable"] as? Bool == true ? "yes" : text(config["unavailableReason"], empty: "no"),
            ]
        }
        let table = rows.isEmpty ? "No Run Configurations." : table(["NAME", "KIND", "MODE", "DEVICE", "RUNNABLE"], rows)
        return table + problems(data)
    }

    static func devices(_ data: [String: Any]) -> String {
        let rows = (data["devices"] as? [[String: Any]] ?? []).map { device in
            [
                text(device["name"]), text(device["platform"]), text(device["kind"]), text(device["state"]),
                text(device["connection"], empty: "-"), text(device["lastUsed"], empty: "never"), text(device["id"]),
            ]
        }
        let table = rows.isEmpty ? "No Devices." : table(["NAME", "PLATFORM", "KIND", "STATE", "VIA", "LAST USED", "ID"], rows)
        return table + problems(data)
    }

    static func runs(_ data: [String: Any]) -> String {
        let runs = data["runs"] as? [[String: Any]] ?? []
        if let run = data["run"] as? [String: Any] { return runBlock(run) }
        guard !runs.isEmpty else {
            guard let last = data["last"] as? [String: Any] else { return "No Runs yet." }
            return "No Runs now. Last: \(text(last["title"])) on \(text(last["device"], empty: "no Device"))"
        }
        let rows = runs.map { run in
            [
                String(text(run["id"]).prefix(8)).lowercased(), text(run["state"]), text(run["project"]), text(run["config"]),
                text((run["device"] as? [String: Any])?["name"], empty: "-"), text(run["logFile"], empty: "-"),
            ]
        }
        return table(["RUN", "STATE", "PROJECT", "CONFIG", "DEVICE", "LOG FILE"], rows)
    }

    /// The lines as they are, one per row: what an agent pipes into `grep` or reads whole.
    static func logs(_ data: [String: Any]) -> String {
        (data["lines"] as? [[String: Any]] ?? []).map { text($0["text"]) }.joined(separator: "\n")
    }

    static func logPath(_ data: [String: Any]) -> String {
        text(data["logFile"])
    }

    static func match(_ data: [String: Any]) -> String {
        text((data["line"] as? [String: Any])?["text"])
    }

    /// One Run, with the two lines an agent needs next: where its Log File is and how to read it.
    static func run(_ data: [String: Any]) -> String {
        guard let run = data["run"] as? [String: Any] else { return stopped(data) }
        return runBlock(run)
    }

    static func runBlock(_ run: [String: Any]) -> String {
        let id = text(run["id"]).prefix(8).lowercased()
        let device = text((run["device"] as? [String: Any])?["name"], empty: "no Device")
        let branch = text(run["worktree"]).isEmpty ? "" : " [\(text(run["worktree"]))]"
        var lines = ["Run \(id)  \(text(run["state"]))  \(text(run["project"])) · \(text(run["config"]))\(branch)  on \(device)"]
        if run["canReload"] as? Bool == true { lines.append("  reload:   cleat reload \(id)") }
        lines.append("  log file: \(text(run["logFile"], empty: "-"))")
        lines.append("  logs:     \(text(run["logs"]))")
        if let message = run["detail"] as? String, run["state"] as? String == "failed" { lines.append("  detail:   \(message)") }
        if let reason = run["error"] as? String { lines.append("  error:    \(reason)") }
        return lines.joined(separator: "\n")
    }

    static func stopped(_ data: [String: Any]) -> String {
        let runs = data["stopped"] as? [[String: Any]] ?? []
        return runs.isEmpty ? "No active Runs." : "Stopped:\n" + runs.map(runBlock).joined(separator: "\n")
    }

    static func reload(_ data: [String: Any]) -> String {
        let message = text(data["message"])
        return (message.isEmpty ? "" : message + "\n") + runBlock(data["run"] as? [String: Any] ?? [:])
    }

    static func doctor(_ data: [String: Any]) -> String {
        let checks = data["checks"] as? [[String: Any]] ?? []
        var lines = checks.map { check -> String in
            let mark = check["ok"] as? Bool == true ? "ok  " : (check["required"] as? Bool == true ? "FAIL" : "warn")
            var line = "\(mark)  \(text(check["name"])): \(text(check["detail"]))"
            if let fix = check["fix"] as? String { line += "\n      fix: \(fix)" }
            return line
        }
        lines.append(data["ok"] as? Bool == true ? "Ready." : "Not ready: fix the FAIL lines.")
        return lines.joined(separator: "\n")
    }

    static func alreadySetUp(_ data: [String: Any]) -> String {
        var lines = ["\(text(data["root"])) is already set up for Cleat. `cleat init --update` brings the guide up to date."]
        lines += runLines(data)
        return lines.joined(separator: "\n")
    }

    static func initChanges(_ data: [String: Any]) -> String {
        let dryRun = data["dryRun"] as? Bool == true
        var lines = [(dryRun ? "Would change " : "Set up ") + text(data["root"])]
        lines += (data["changes"] as? [[String: Any]] ?? []).map { "  \(text($0["action"]))  \(text($0["path"]))" }
        lines += runLines(data)
        return lines.joined(separator: "\n")
    }

    private static func runLines(_ data: [String: Any]) -> [String] {
        let found = data["runLines"] as? [[String: Any]] ?? []
        guard !found.isEmpty else { return [] }
        return ["These lines still run the app without Cleat; change them if you want:"]
            + found.map { "  \(text($0["file"])):\(text($0["line"])): \(text($0["text"]))" }
    }

    private static func problems(_ data: [String: Any]) -> String {
        let items = (data["problems"] as? [Any] ?? []).map { item -> String in
            if let text = item as? String { return text }
            let object = item as? [String: Any] ?? [:]
            return "\(text(object["source"])): \(text(object["message"]))"
        }
        return items.isEmpty ? "" : "\n\nProblems:\n" + items.map { "  \($0)" }.joined(separator: "\n")
    }

    private static func text(_ value: Any?, empty: String = "") -> String {
        guard let value, !(value is NSNull) else { return empty }
        let string = "\(value)"
        return string.isEmpty ? empty : string
    }

    private static func list(_ value: Any?) -> String {
        let items = (value as? [Any] ?? []).map { "\($0)" }
        return items.isEmpty ? "-" : items.joined(separator: ",")
    }

    /// Columns padded to the widest cell.
    static func table(_ header: [String], _ rows: [[String]]) -> String {
        let all = [header] + rows
        let widths = header.indices.map { column in all.map { $0[column].count }.max() ?? 0 }
        return all.map { row in
            row.indices.map { column in
                column == row.count - 1 ? row[column] : row[column].padding(toLength: widths[column] + 2, withPad: " ", startingAt: 0)
            }.joined()
        }.joined(separator: "\n")
    }
}
