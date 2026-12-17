/// A named recipe for starting something in a Project (see CONTEXT.md).
struct RunConfiguration: Identifiable, Hashable, Sendable {
    enum Source: Hashable, Sendable {
        case stack(Stack)
        case tasks
        case launch
    }

    var name: String
    var source: Source
    var kind: Kind
    /// Tasks that must succeed first (`preLaunchTask`, `dependsOn`).
    var prerequisites: TaskPlan?
    /// Why it cannot run. Unsupported entries are listed, never dropped (ADR-0005).
    var unavailableReason: String?

    var id: String { "\(source)|\(name)" }

    /// Under which the user's choices for it are remembered.
    func memoryKey(in project: Project) -> String {
        "\(project.id)|\(id)"
    }

    enum Kind: Hashable, Sendable {
        case flutter(FlutterLaunch)
        case android(module: String, variant: String)
        case ios(root: String, container: String, scheme: String, configuration: String)
        case command(CommandStep)
        /// Only runs its prerequisites.
        case tasksOnly
    }

    var needsDevice: Bool {
        switch kind {
        case let .flutter(launch): launch.deviceID == nil
        case .android, .ios: true
        case .command, .tasksOnly: false
        }
    }

    /// Whether the Run Configuration can start on `device`.
    func supports(_ device: Device) -> Bool {
        switch kind {
        case .flutter: true
        case .android: device.platform == .android
        case .ios: device.platform == .ios
        case .command, .tasksOnly: false
        }
    }

    static func unavailable(_ name: String, source: Source, reason: String) -> RunConfiguration {
        RunConfiguration(name: name, source: source, kind: .tasksOnly, unavailableReason: reason)
    }
}

struct FlutterLaunch: Hashable, Sendable {
    var workingDirectory: String
    var target: String?
    var flavor: String?
    var mode: Mode = .debug
    var toolArguments: [String] = []
    var arguments: [String] = []
    var environment: [String: String] = [:]
    /// Fixed by `launch.json`; otherwise the user picks.
    var deviceID: String?

    enum Mode: String, Hashable, Sendable {
        case debug, profile, release
    }

    func commandArguments(deviceID chosen: String?) -> [String] {
        var result = ["run", "--machine"]
        if let device = deviceID ?? chosen { result += ["-d", device] }
        if let flavor { result += ["--flavor", flavor] }
        if let target { result += ["-t", target] }
        return result + ["--\(mode.rawValue)"] + toolArguments + arguments
    }
}

/// One command to execute.
struct CommandStep: Hashable, Sendable {
    enum Line: Hashable, Sendable {
        /// Run by the user's login shell.
        case shell(String)
        case process(executable: String, arguments: [String])
    }

    var label: String
    var line: Line
    var workingDirectory: String
    var environment: [String: String] = [:]
    /// A watcher that never exits; later steps do not wait for it.
    var isBackground = false

    /// The step with Extra Arguments at its end: a shell reads them as typed, a process gets
    /// their `words`.
    func appending(_ extra: String, words: [String]) -> CommandStep {
        guard !words.isEmpty else { return self }
        var step = self
        switch line {
        case let .shell(command): step.line = .shell("\(command) \(extra)")
        case let .process(executable, arguments):
            step.line = .process(executable: executable, arguments: arguments + words)
        }
        return step
    }

    var displayText: String {
        switch line {
        case let .shell(command): command
        case let .process(executable, arguments): ([executable] + arguments).joined(separator: " ")
        }
    }
}

/// A task with the tasks it depends on.
struct TaskPlan: Hashable, Sendable {
    var label: String
    /// `nil` for a task that only groups others.
    var step: CommandStep?
    var dependencies: [TaskPlan] = []
    var runsDependenciesInSequence = false
}
