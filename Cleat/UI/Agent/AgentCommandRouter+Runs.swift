import Foundation

extension AgentCommandRouter {
    /// The Runs of this session, newest first, and the last Run started. With `run`, only that one.
    func runsList(_ args: AgentArguments) -> AgentResult {
        if args.string("run") != nil {
            switch resolveRun(args) {
            case let .failure(error): return .error(error)
            case let .success(run): return .data(["run": Self.json(run)])
            }
        }
        let runs = sources.runs.runs.sorted { $0.startedAt > $1.startedAt }
        var last = JSONValue.null
        if let record = sources.lastRun.last {
            last = [
                "title": .string(record.title), "projectId": .string(record.projectID.uuidString),
                "configId": .string(record.configurationID), "device": JSONValue(record.deviceName),
            ]
        }
        return .data(["runs": .array(runs.map(Self.json)), "last": last])
    }

    func resolveRun(_ args: AgentArguments) -> Result<Run, AgentError> {
        let runs = sources.runs.runs
        let entries = runs.map { RunReference.Entry(id: $0.id, startedAt: $0.startedAt) }
        return RunReference.resolve(entries, query: args.string("run")).map { id in runs.first { $0.id == id }! }
    }

    /// Stops one Run, or every active Run with `all`. Stopping a Run that has ended is not an error.
    func stop(_ args: AgentArguments) async -> AgentResult {
        if args.bool("all") {
            let active = sources.runs.active
            await sources.runs.stopAll()
            return .data(["stopped": .array(active.map(Self.json))])
        }
        guard args.string("run") != nil else {
            return .error(.usage("Say which Run to stop, or pass --all.", next: "cleat runs"))
        }
        switch resolveRun(args) {
        case let .failure(error):
            return .error(error)
        case let .success(run):
            await sources.runsModel.stop(run)
            return .data(["run": Self.json(run)])
        }
    }

    /// Starts the Run again, on the same Device. The new Run has its own id and Log File.
    func restart(_ args: AgentArguments) async -> AgentResult {
        if let problem = Self.waitProblem(args) { return .error(problem) }
        switch resolveRun(args) {
        case let .failure(error):
            return .error(error)
        case let .success(run):
            let restarted = await sources.runsModel.restart(run)
            enableLogFile(restarted)
            return await settle(restarted, args)
        }
    }

    /// Hot reload, or hot restart with `full`. Only a Flutter Run that is up can.
    func reload(_ args: AgentArguments) async -> AgentResult {
        switch resolveRun(args) {
        case let .failure(error):
            return .error(error)
        case let .success(run):
            guard run.canReload else {
                return .error(
                    AgentError(code: .unsupported, message: "This Run cannot reload: only a Flutter Run that is running can.", next: "cleat restart \(Self.shortID(run))"),
                    data: ["run": Self.json(run)])
            }
            await run.reload(fullRestart: args.bool("full"))
            let data: JSONValue = ["run": Self.json(run), "message": JSONValue(run.reloadMessage)]
            guard run.reloadFailed else { return .data(data) }
            return .error(.failed(run.reloadMessage ?? "The reload failed.", next: "cleat logs \(Self.shortID(run)) --level error"), data: data)
        }
    }

    static func shortID(_ run: Run) -> String {
        String(run.id.uuidString.prefix(8)).lowercased()
    }

    static func json(_ run: Run) -> JSONValue {
        [
            "id": .string(run.id.uuidString), "project": .string(run.project.name),
            "worktree": JSONValue(run.project.branchName),
            "config": .string(run.configuration.name),
            "device": run.device.map { ["id": .string($0.id), "name": .string($0.name)] } ?? .null,
            "state": .string(run.state.agentName), "detail": .string(run.state.title),
            "error": JSONValue(run.state.failureMessage),
            "canReload": .bool(run.canReload),
            "startedAt": .string(run.startedAt.agentText), "endedAt": JSONValue(run.endedAt?.agentText),
            "logFile": JSONValue(run.stream.fileURL?.path(percentEncoded: false)),
            "logs": .string("cleat logs \(shortID(run))"),
        ]
    }
}

extension RunState {
    var agentName: String {
        switch self {
        case .starting: "starting"
        case .running: "running"
        case .stopped: "stopped"
        case .failed: "failed"
        }
    }
}
