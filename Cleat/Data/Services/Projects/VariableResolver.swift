import Foundation

/// Why an editor entry cannot become a command.
struct Untranslatable: Error, Equatable {
    var reason: String
}

/// `${workspaceFolder}` and `${env:NAME}`. Anything else needs the editor.
struct VariableResolver {
    var workspace: String
    var environment: [String: String]

    func resolve(_ text: String) throws(Untranslatable) -> String {
        var result = ""
        var rest = Substring(text)
        while let match = rest.firstMatch(of: /\$\{([^}]*)\}/) {
            result += rest[..<match.range.lowerBound]
            result += try value(of: String(match.output.1))
            rest = rest[match.range.upperBound...]
        }
        return result + rest
    }

    func resolve(_ values: [String]) throws(Untranslatable) -> [String] {
        var resolved: [String] = []
        for value in values { resolved.append(try resolve(value)) }
        return resolved
    }

    func resolve(_ values: [String: String]) throws(Untranslatable) -> [String: String] {
        var resolved: [String: String] = [:]
        for (key, value) in values { resolved[key] = try resolve(value) }
        return resolved
    }

    /// An absolute folder for `path`, relative to the workspace.
    func folder(_ path: String?) throws(Untranslatable) -> String {
        guard let path, !path.isEmpty else { return workspace }
        let resolved = try resolve(path)
        let absolute = resolved.hasPrefix("/") ? resolved : (workspace as NSString).appendingPathComponent(resolved)
        return (absolute as NSString).standardizingPath
    }

    private func value(of variable: String) throws(Untranslatable) -> String {
        switch variable {
        case "workspaceFolder", "workspaceRoot": return workspace
        case "workspaceFolderBasename": return (workspace as NSString).lastPathComponent
        case let name where name.hasPrefix("env:"): return environment[String(name.dropFirst(4))] ?? ""
        case let name where name.hasPrefix("input:") || name.hasPrefix("command:"):
            throw Untranslatable(reason: "Uses ${\(name)}, which only the editor can answer.")
        default:
            throw Untranslatable(reason: "Uses ${\(variable)}, which is not supported.")
        }
    }
}

extension Dictionary where Key == String, Value == Any {
    /// The entry with its `osx` block merged over it.
    var applyingMacOverrides: [String: Any] {
        var result = self
        for (key, value) in self["osx"] as? [String: Any] ?? [:] {
            if let nested = value as? [String: Any], let base = result[key] as? [String: Any] {
                result[key] = base.merging(nested) { _, new in new }
            } else {
                result[key] = value
            }
        }
        return result
    }

    func stringList(_ key: String) -> [String] {
        (self[key] as? [Any] ?? []).compactMap { $0 as? String }
    }

    func stringMap(_ key: String) -> [String: String] {
        (self[key] as? [String: Any] ?? [:]).compactMapValues { value in
            (value as? String) ?? (value as? NSNumber)?.stringValue
        }
    }
}
