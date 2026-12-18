import Foundation

/// `launch.json` entries as the commands they would start (US-022, ADR-0005).
struct LaunchTranslator {
    var resolver: VariableResolver
    var tasks: TaskTranslator
    /// Reads an `envFile`.
    var readFile: (String) -> String? = { try? String(contentsOfFile: $0, encoding: .utf8) }
    /// Looks for a `pubspec.yaml`.
    var fileExists: (String) -> Bool = { FileManager.default.fileExists(atPath: $0) }

    func configurations(file: [String: Any]?) -> [RunConfiguration] {
        let entries = (file?["configurations"] as? [[String: Any]] ?? []).map(\.applyingMacOverrides)
        let compounds = (file?["compounds"] as? [[String: Any]] ?? []).map { compound in
            RunConfiguration.unavailable(
                compound["name"] as? String ?? "Compound", source: .launch,
                reason: "Compounds are not supported. Start each configuration on its own.")
        }
        return entries.map(configuration) + compounds
    }

    private func configuration(_ entry: [String: Any]) -> RunConfiguration {
        let name = entry["name"] as? String ?? "Unnamed configuration"
        do throws(Untranslatable) {
            var configuration = RunConfiguration(name: name, source: .launch, kind: try kind(entry, name: name))
            if let task = entry["preLaunchTask"] as? String {
                guard !task.hasPrefix("$") else { throw Untranslatable(reason: "Uses \(task) as its preLaunchTask.") }
                configuration.prerequisites = try tasks.plan(forLabel: task)
            }
            return configuration
        } catch {
            return .unavailable(name, source: .launch, reason: error.reason)
        }
    }

    private func kind(_ entry: [String: Any], name: String) throws(Untranslatable) -> RunConfiguration.Kind {
        let attaching = entry["request"] as? String == "attach"
        // Only Flutter attaches without a debugger: `flutter attach` hot reloads and reads the log.
        guard !attaching || entry["type"] as? String == "dart" else {
            throw Untranslatable(reason: "Attaching to a running program needs a debugger.")
        }
        switch entry["type"] as? String {
        case "dart": return .flutter(try flutter(entry, attaching: attaching))
        case "node", "pwa-node": return .command(try node(entry, name: name))
        case "python", "debugpy": return .command(try python(entry, name: name))
        case let type: throw Untranslatable(reason: "Type “\(type ?? "none")” is not supported.")
        }
    }

    /// What the Dart extension asks the user for when it attaches: Flutter finds the app instead.
    private static let promptForServiceURI = "${command:dart.promptForVmService}"

    private func flutter(_ entry: [String: Any], attaching: Bool) throws(Untranslatable) -> FlutterLaunch {
        var launch = FlutterLaunch(workingDirectory: try resolver.folder(entry["cwd"] as? String))
        launch.attaches = attaching
        if attaching, entry["vmServiceUri"] as? String != Self.promptForServiceURI {
            launch.debugURL = try optional(entry["vmServiceUri"])
        }
        launch.target = try optional(entry["program"])
        // Without a `cwd`, the Dart extension runs in the package that holds the program.
        if (entry["cwd"] as? String)?.isEmpty ?? true { moveToPackage(&launch) }
        launch.arguments = try resolver.resolve(entry.stringList("args"))
        launch.toolArguments = try resolver.resolve(entry.stringList("toolArgs"))
        launch.deviceID = try optional(entry["deviceId"])
        launch.environment = try environment(entry)
        if let mode = entry["flutterMode"] as? String {
            guard let known = FlutterLaunch.Mode(rawValue: mode) else {
                throw Untranslatable(reason: "flutterMode “\(mode)” is not debug, profile or release.")
            }
            launch.mode = known
        }
        return launch
    }

    /// Runs from the folder of the nearest `pubspec.yaml` above the target, inside the workspace,
    /// with the target relative to it. A Project whose app lives in a subfolder (`slide/`) has no
    /// `pubspec.yaml` at its root.
    private func moveToPackage(_ launch: inout FlutterLaunch) {
        guard let target = launch.target, !target.isEmpty else { return }
        let root = launch.workingDirectory.trimmingSuffix("/")
        let path = target.hasPrefix("/") ? target : "\(root)/\(target)"
        var folder = (path as NSString).deletingLastPathComponent
        while folder.hasPrefix(root), folder.count >= root.count {
            if fileExists("\(folder)/pubspec.yaml") {
                guard folder != root else { return }
                launch.workingDirectory = folder
                launch.target = String(path.dropFirst(folder.count + 1))
                return
            }
            if folder == root { return }
            folder = (folder as NSString).deletingLastPathComponent
        }
    }

    private func node(_ entry: [String: Any], name: String) throws(Untranslatable) -> CommandStep {
        let executable = try optional(entry["runtimeExecutable"]) ?? "node"
        var arguments = try resolver.resolve(entry.stringList("runtimeArgs"))
        if let program = try optional(entry["program"]) { arguments.append(program) }
        arguments += try resolver.resolve(entry.stringList("args"))
        return try step(entry, name: name, executable: executable, arguments: arguments)
    }

    private func python(_ entry: [String: Any], name: String) throws(Untranslatable) -> CommandStep {
        let executable = try optional(entry["python"]) ?? "python3"
        var arguments: [String]
        if let module = try optional(entry["module"]) {
            arguments = ["-m", module]
        } else if let program = try optional(entry["program"]) {
            arguments = [program]
        } else {
            throw Untranslatable(reason: "It has neither “program” nor “module”.")
        }
        arguments += try resolver.resolve(entry.stringList("args"))
        return try step(entry, name: name, executable: executable, arguments: arguments)
    }

    private func step(_ entry: [String: Any], name: String, executable: String, arguments: [String])
        throws(Untranslatable) -> CommandStep {
        CommandStep(
            label: name, line: .process(executable: executable, arguments: arguments),
            workingDirectory: try resolver.folder(entry["cwd"] as? String),
            environment: try environment(entry))
    }

    /// `envFile`, overridden by `env`.
    private func environment(_ entry: [String: Any]) throws(Untranslatable) -> [String: String] {
        var result: [String: String] = [:]
        if let file = try optional(entry["envFile"]) {
            guard let text = readFile(try resolver.folder(file)) else {
                throw Untranslatable(reason: "envFile \(file) could not be read.")
            }
            result = Self.dotenv(text)
        }
        return result.merging(try resolver.resolve(entry.stringMap("env"))) { _, new in new }
    }

    private func optional(_ value: Any?) throws(Untranslatable) -> String? {
        guard let text = value as? String, !text.isEmpty else { return nil }
        return try resolver.resolve(text)
    }

    static func dotenv(_ text: String) -> [String: String] {
        var result: [String: String] = [:]
        for line in text.lines.map(\.trimmed) where !line.hasPrefix("#") {
            guard let separator = line.firstIndex(of: "=") else { continue }
            let key = String(line[..<separator]).trimmed.replacingOccurrences(of: "export ", with: "")
            var value = String(line[line.index(after: separator)...]).trimmed
            if value.count > 1, let quote = value.first, "\"'".contains(quote), value.last == quote {
                value = String(value.dropFirst().dropLast())
            }
            result[key] = value
        }
        return result
    }
}
