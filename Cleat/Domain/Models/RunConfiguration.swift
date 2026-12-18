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
        "\(project.checkoutKey)|\(id)"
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

    /// A Flutter recipe derived from the Stack also builds in profile and release: the same files,
    /// another mode. The editor files say their own mode, so theirs are left alone.
    var modeVariants: [RunConfiguration] {
        guard source == .stack(.flutter), case let .flutter(launch) = kind, launch.writtenMode == nil
        else { return [self] }
        return [self] + [FlutterLaunch.Mode.profile, .release].map { mode in
            var other = launch
            other.mode = mode
            var variant = self
            variant.name = "\(name) · \(mode.rawValue)"
            variant.kind = .flutter(other)
            return variant
        }
    }

    /// The same recipe attached to the app already running, in the mode it was built in. Only a
    /// derived Flutter recipe has one: the editor files say for themselves whether they attach.
    var attachVariant: RunConfiguration? {
        guard source == .stack(.flutter), case var .flutter(launch) = kind, !launch.attaches else { return nil }
        launch.attaches = true
        var variant = self
        variant.name = "\(name) · attach"
        variant.kind = .flutter(launch)
        return variant
    }

    /// Everything the Project screen composes from one recipe: its modes, then attaching to it.
    var composableVariants: [RunConfiguration] {
        modeVariants + [attachVariant].compactMap { $0 }
    }

    /// Whether it connects to an app that is already running.
    var attaches: Bool {
        if case let .flutter(launch) = kind { launch.attaches } else { false }
    }

    /// What the Run types, as far as it is known before it starts.
    func commandPreview(extraArguments: String) -> String {
        let command = switch kind {
        case let .flutter(launch):
            (["flutter"] + launch.commandArguments(deviceID: nil).filter { $0 != "--machine" })
                .joined(separator: " ")
        case let .android(module, variant):
            "gradlew :\(module):install\(variant.prefix(1).uppercased())\(variant.dropFirst())"
        case let .ios(_, _, scheme, configuration):
            "xcodebuild -scheme \(scheme.contains(" ") ? scheme.shellQuoted : scheme) -configuration \(configuration)"
        case let .command(step): step.displayText
        case .tasksOnly: ""
        }
        return [command, extraArguments].filter { !$0.isEmpty }.joined(separator: " ")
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
    /// Connects to an app that is already running (`flutter attach`) instead of building one.
    var attaches = false
    /// Where the running app's Dart VM Service listens. Without it Flutter looks for the app on
    /// the Device.
    var debugURL: String?

    enum Mode: String, Hashable, Sendable {
        case debug, profile, release
    }

    /// The mode written among its own arguments, as `launch.json` entries often do with `--profile`.
    var writtenMode: Mode? {
        let written = toolArguments + arguments
        return [Mode.release, .profile, .debug].first { written.contains("--\($0.rawValue)") }
    }

    var effectiveMode: Mode { writtenMode ?? mode }

    /// The flavor it builds, whether set as such or written among its arguments.
    var effectiveFlavor: String? {
        let written = toolArguments + arguments
        for (index, word) in written.enumerated() {
            if word == "--flavor", index + 1 < written.count { return written[index + 1] }
            if word.hasPrefix("--flavor=") { return String(word.dropFirst("--flavor=".count)) }
        }
        return flavor
    }

    func commandArguments(deviceID chosen: String?) -> [String] {
        var result = [attaches ? "attach" : "run", "--machine"]
        if let device = deviceID ?? chosen { result += ["-d", device] }
        // An app that is already built has its flavor.
        if let flavor, !attaches { result += ["--flavor", flavor] }
        if let target { result += ["-t", target] }
        if let debugURL, attaches { result += ["--debug-url", debugURL] }
        // Flutter rejects two build modes, so a written one takes the place of ours.
        let modeFlag = writtenMode == nil ? ["--\(mode.rawValue)"] : []
        return result + modeFlag + toolArguments + arguments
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
