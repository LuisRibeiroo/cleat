import Foundation

extension AgentCommandRouter {
    /// How long `run` waits for the Run to come up, and for a Device to boot, unless `timeout` says.
    static let defaultWaitSeconds = 300

    private enum Pick {
        case device(Device)
        case answer(AgentResult)
    }

    /// Starts the Run Configuration of a Project on a Device, or restarts the one already there.
    func run(_ args: AgentArguments) async -> AgentResult {
        if let problem = Self.waitProblem(args) { return .error(problem) }
        let found: Project
        switch project(args) {
        case let .failure(error): return .error(error)
        case let .success(project): found = project
        }
        let complete = await sources.projects.prepare(found.id)
        let configurations = sources.projects.configurations(for: found.id)
        let configuration: RunConfiguration
        switch ConfigurationMatcher.resolve(configurations, query: args.string("config")) {
        case var .failure(error):
            if !complete { error.message += " " + Self.incompleteNote }
            return .error(error)
        case let .success(chosen): configuration = chosen
        }
        var device: Device?
        if configuration.needsDevice {
            switch await pickDevice(for: configuration, of: found, args) {
            case let .answer(answer): return answer
            case let .device(picked): device = picked
            }
        }
        let run = await sources.runsModel.launch(configuration, of: found, on: device, asNew: args.bool("new"))
        enableLogFile(run)
        return await settle(run, args)
    }

    /// `--wait` is checked before anything starts, so a typo does not start a Run.
    static func waitProblem(_ args: AgentArguments) -> AgentError? {
        guard let wait = args.string("wait"), !["ready", "none"].contains(wait) else { return nil }
        return .usage("--wait is ready or none.", next: "cleat run --wait ready")
    }

    /// The Log File is the quick link in every answer, so the command line turns it on for its Runs.
    func enableLogFile(_ run: Run) {
        if run.stream.fileURL == nil { try? sources.logs.setWriting(true, for: run.stream) }
    }

    /// Waits as `--wait` says: `ready` until the Run is up or has ended, `none` not at all.
    func settle(_ run: Run, _ args: AgentArguments) async -> AgentResult {
        let wait = args.string("wait") ?? "ready"
        let limit = args.int("timeout") ?? Self.defaultWaitSeconds
        if wait == "ready" {
            let deadline = ContinuousClock.now + .seconds(limit)
            while run.state == .starting, ContinuousClock.now < deadline { try? await Task.sleep(for: .milliseconds(200)) }
        }
        let data: JSONValue = ["run": Self.json(run)]
        switch run.state {
        case let .failed(message, _):
            return .error(.failed(message, next: Self.shortID(run).isEmpty ? nil : "cleat logs \(Self.shortID(run)) --level error"), data: data)
        case .starting where wait == "ready":
            let error = AgentError(code: .timeout, message: "The Run is still starting after \(limit) s. It keeps going.", next: "cleat status \(Self.shortID(run))")
            return .error(error, data: data)
        default:
            return .data(data)
        }
    }

    private func pickDevice(for configuration: RunConfiguration, of project: Project, _ args: AgentArguments) async -> Pick {
        await sources.devices.refresh()
        let compatible = sources.devices.byRecentUse(sources.devices.devices.filter(configuration.supports))
        let command = Self.command(for: project, configuration, args)
        guard let query = args.string("device") else {
            let ready = compatible.filter(\.isReady)
            let message = "This Run Configuration needs a Device. \(DeviceMatcher.list(ready.isEmpty ? compatible : ready))"
            return .answer(.error(.usage(message, next: "\(command) --device <id>")))
        }
        let last = sources.runsModel.lastDevice(for: configuration, of: project)
        switch DeviceMatcher.resolve(compatible, query: query, last: last) {
        case let .failure(error): return .answer(.error(error))
        case let .success(device): return await prepare(device, command: command, args)
        }
    }

    /// A ready Device is used as it is. A Virtual Device that is off is booted with `--boot`; a
    /// Physical Device that is not ready is the user's to bring back.
    private func prepare(_ device: Device, command: String, _ args: AgentArguments) async -> Pick {
        switch DeviceMatcher.readiness(of: device) {
        case .ready:
            return .device(device)
        case let .needsUser(why):
            let handoff = AgentHandoff(where: "On the Device “\(device.name)”", why: why, then: command, open: "cleat open devices")
            return .answer(.handoff(handoff))
        case .needsBoot:
            guard args.bool("boot") else {
                return .answer(.error(.usage("“\(device.name)” is not running. Add --boot to start it and wait.", next: "\(command) --boot")))
            }
            return await boot(device, args)
        }
    }

    private func boot(_ device: Device, _ args: AgentArguments) async -> Pick {
        if device.state == .shutdown {
            await sources.deviceActions.request(.boot, on: device)
            if let message = sources.deviceActions.error(for: device.id) {
                return .answer(.error(.failed("Could not boot “\(device.name)”: \(message)", next: "cleat devices")))
            }
        }
        let deadline = ContinuousClock.now + .seconds(args.int("timeout") ?? Self.defaultWaitSeconds)
        while ContinuousClock.now < deadline {
            await sources.devices.refresh()
            if let current = sources.devices.devices.first(where: { $0.id == device.id }), current.isReady { return .device(current) }
            try? await Task.sleep(for: .seconds(2))
        }
        return .answer(.error(AgentError(code: .timeout, message: "“\(device.name)” did not become ready in time.", next: "cleat devices")))
    }

    /// The command that repeats this request, for the answers that say what to run next.
    static func command(for project: Project, _ configuration: RunConfiguration, _ args: AgentArguments) -> String {
        var parts = ["cleat run", "--project", project.name.shellQuoted, "--config", configuration.name.shellQuoted]
        if let device = args.string("device") { parts += ["--device", device.shellQuoted] }
        if args.bool("new") { parts.append("--new") }
        return parts.joined(separator: " ")
    }
}
