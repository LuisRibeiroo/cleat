import Foundation

/// `tasks.json` entries as commands (US-021).
struct TaskTranslator {
    private let resolver: VariableResolver
    private let tasks: [[String: Any]]
    private let globals: [String: Any]

    init(file: [String: Any]?, resolver: VariableResolver) {
        self.resolver = resolver
        let file = file?.applyingMacOverrides ?? [:]
        globals = file
        tasks = (file["tasks"] as? [[String: Any]] ?? []).map(\.applyingMacOverrides)
    }

    func configurations() -> [RunConfiguration] {
        tasks.map { task in
            let label = Self.label(task)
            do throws(Untranslatable) {
                let plan = try plan(for: task, seen: [])
                return RunConfiguration(
                    name: label, source: .tasks, kind: plan.step.map { .command($0) } ?? .tasksOnly,
                    prerequisites: plan.dependencies.isEmpty ? nil : TaskPlan(
                        label: label, dependencies: plan.dependencies,
                        runsDependenciesInSequence: plan.runsDependenciesInSequence))
            } catch {
                return .unavailable(label, source: .tasks, reason: error.reason)
            }
        }
    }

    /// The task named `label`, with everything it depends on.
    func plan(forLabel label: String) throws(Untranslatable) -> TaskPlan {
        try plan(forLabel: label, seen: [])
    }

    private func plan(forLabel label: String, seen: Set<String>) throws(Untranslatable) -> TaskPlan {
        guard !seen.contains(label) else { throw Untranslatable(reason: "Task “\(label)” depends on itself.") }
        guard let task = tasks.first(where: { Self.label($0) == label }) else {
            throw Untranslatable(reason: "Task “\(label)” is not in tasks.json.")
        }
        return try plan(for: task, seen: seen)
    }

    private func plan(for task: [String: Any], seen: Set<String>) throws(Untranslatable) -> TaskPlan {
        let label = Self.label(task)
        let names = (task["dependsOn"] as? String).map { [$0] } ?? task.stringList("dependsOn")
        var dependencies: [TaskPlan] = []
        for name in names {
            dependencies.append(try plan(forLabel: name, seen: seen.union([label])))
        }
        return TaskPlan(
            label: label, step: try step(for: task, hasDependencies: !names.isEmpty), dependencies: dependencies,
            runsDependenciesInSequence: task["dependsOrder"] as? String == "sequence")
    }

    private func step(for task: [String: Any], hasDependencies: Bool) throws(Untranslatable) -> CommandStep? {
        let type = task["type"] as? String
        if type == nil && task["command"] == nil && hasDependencies { return nil }
        let options = (globals["options"] as? [String: Any] ?? [:])
            .merging(task["options"] as? [String: Any] ?? [:]) { _, new in new }
        var step = CommandStep(
            label: Self.label(task), line: .shell(""),
            workingDirectory: try resolver.folder(options["cwd"] as? String),
            environment: try resolver.resolve(options.stringMap("env")),
            isBackground: task["isBackground"] as? Bool ?? false)
        switch type {
        case "shell":
            step.line = .shell(try shellLine(task))
        case "process":
            step.line = .process(
                executable: try resolver.resolve(try command(task)),
                arguments: try resolver.resolve(Self.arguments(task).map(\.value)))
        case "npm":
            guard let script = task["script"] as? String else {
                throw Untranslatable(reason: "The npm task has no “script”.")
            }
            step.line = .process(executable: "npm", arguments: ["run", script])
            if let folder = task["path"] as? String { step.workingDirectory = try resolver.folder(folder) }
        default:
            throw Untranslatable(reason: "Task type “\(type ?? "none")” is not supported.")
        }
        return step
    }

    private func command(_ task: [String: Any]) throws(Untranslatable) -> String {
        let value = task["command"]
        if let text = value as? String { return text }
        if let text = (value as? [String: Any])?["value"] as? String { return text }
        throw Untranslatable(reason: "The task has no “command”.")
    }

    private func shellLine(_ task: [String: Any]) throws(Untranslatable) -> String {
        var parts = [try resolver.resolve(try command(task))]
        for argument in Self.arguments(task) {
            parts.append(Self.quote(try resolver.resolve(argument.value), style: argument.quoting))
        }
        return parts.joined(separator: " ")
    }

    private static func arguments(_ task: [String: Any]) -> [(value: String, quoting: String?)] {
        (task["args"] as? [Any] ?? []).compactMap { argument in
            if let text = argument as? String { return (text, nil) }
            guard let object = argument as? [String: Any], let text = object["value"] as? String else { return nil }
            return (text, object["quoting"] as? String)
        }
    }

    /// As the editor does: an argument with spaces is quoted, unless it says how.
    static func quote(_ value: String, style: String?) -> String {
        switch style {
        case "weak": "\"\(value)\""
        case "escape": value.replacingOccurrences(of: " ", with: "\\ ")
        case "strong": singleQuoted(value)
        default: value.contains(where: \.isWhitespace) ? singleQuoted(value) : value
        }
    }

    static func singleQuoted(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    static func label(_ task: [String: Any]) -> String {
        if let label = (task["label"] ?? task["taskName"]) as? String { return label }
        if let script = task["script"] as? String { return "npm: \(script)" }
        return task["command"] as? String ?? "Unnamed task"
    }
}
