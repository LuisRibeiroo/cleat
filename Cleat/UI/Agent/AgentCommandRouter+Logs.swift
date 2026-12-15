import Foundation

extension AgentCommandRouter {
    static let defaultLineCount = 200
    static let defaultFollowWaitSeconds = 120
    private static let pollInterval = Duration.milliseconds(200)

    /// The last lines of a Run's Log Buffer that pass the filters, and whether the cap dropped some.
    func logs(_ args: AgentArguments) async -> AgentResult {
        switch (resolveRun(args), LogQuery.make(level: args.string("level"), grep: args.string("grep"))) {
        case let (.failure(error), _), let (_, .failure(error)):
            return .error(error)
        case let (.success(run), .success(query)):
            let buffer = run.stream.buffer
            let lines = query.last(args.int("n") ?? Self.defaultLineCount, of: buffer.lines)
            var notes: [JSONValue] = []
            if buffer.droppedCount > 0 {
                notes.append(.string("truncated: \(buffer.droppedCount) older lines were dropped by the Log Buffer cap; the Log File has all of them."))
            }
            return .data([
                "run": Self.json(run), "lines": .array(lines.map(Self.json)),
                "truncated": .number(Double(buffer.droppedCount)), "notes": .array(notes),
            ])
        }
    }

    func logsPath(_ args: AgentArguments) -> AgentResult {
        switch resolveRun(args) {
        case let .failure(error):
            return .error(error)
        case let .success(run):
            guard let path = run.stream.fileURL?.path(percentEncoded: false) else {
                return .error(.failed("This Run has no Log File.", next: "cleat logs \(Self.shortID(run))"), data: ["run": Self.json(run)])
            }
            return .data(["logFile": .string(path)])
        }
    }

    /// Waits for a new line that matches `pattern`: 0 on a match, 5 on the timeout, 6 if the Run ends
    /// first. Lines already in the buffer count only with `fromStart`.
    func waitFor(_ args: AgentArguments) async -> AgentResult {
        guard let pattern = args.string("pattern") else {
            return .error(.usage("Say what to wait for.", next: "cleat logs --wait-for 'Reloaded'"))
        }
        switch (resolveRun(args), LogQuery.make(level: args.string("level"), grep: pattern)) {
        case let (.failure(error), _), let (_, .failure(error)):
            return .error(error)
        case let (.success(run), .success(query)):
            let limit = args.int("timeout") ?? Self.defaultFollowWaitSeconds
            let deadline = ContinuousClock.now + .seconds(limit)
            var cursor = args.bool("fromStart") ? -1 : (run.stream.buffer.lines.last?.id ?? -1)
            while true {
                let active = run.state.isActive
                let found = query.after(cursor, in: run.stream.buffer.lines)
                cursor = run.stream.buffer.lines.last?.id ?? cursor
                if let line = found.first { return .data(["event": "match", "line": Self.json(line), "run": Self.json(run)]) }
                if !active {
                    let message = "The Run ended (\(run.state.agentName)) before a line matched “\(pattern)”."
                    return .error(AgentError(code: .ended, message: message, next: "cleat logs \(Self.shortID(run))"), data: ["run": Self.json(run)])
                }
                if ContinuousClock.now >= deadline {
                    let message = "No line matched “\(pattern)” within \(limit) s. The Run keeps going."
                    return .error(AgentError(code: .timeout, message: message, next: "cleat logs \(Self.shortID(run))"), data: ["run": Self.json(run)])
                }
                try? await Task.sleep(for: Self.pollInterval)
            }
        }
    }

    /// The last lines, then each new line as it arrives, until the Run ends (exit with the Run's own
    /// result), the client goes away, or `timeout` passes.
    func follow(_ args: AgentArguments, id: String?, channel: AgentChannel) async {
        switch (resolveRun(args), LogQuery.make(level: args.string("level"), grep: args.string("grep"))) {
        case let (.failure(error), _), let (_, .failure(error)):
            channel.send(.failure(error, id: id))
        case let (.success(run), .success(query)):
            await stream(run, query, args, id: id, channel: channel)
        }
    }

    private func stream(_ run: Run, _ query: LogQuery, _ args: AgentArguments, id: String?, channel: AgentChannel) async {
        let buffer = { run.stream.buffer.lines }
        var cursor = buffer().last?.id ?? -1
        let deadline = args.int("timeout").map { ContinuousClock.now + .seconds($0) }
        guard send(query.last(args.int("n") ?? Self.defaultLineCount, of: buffer()), id: id, channel) else { return }
        while channel.isOpen {
            let active = run.state.isActive
            let fresh = query.after(cursor, in: buffer())
            cursor = buffer().last?.id ?? cursor
            guard send(fresh, id: id, channel) else { return }
            if !active { return end(run, id: id, channel) }
            if let deadline, ContinuousClock.now >= deadline {
                let error = AgentError(code: .timeout, message: "Stopped following after the timeout. The Run keeps going.", next: "cleat logs \(Self.shortID(run)) --follow")
                channel.send(.failure(error, data: ["event": "timeout", "run": Self.json(run)], id: id))
                return
            }
            try? await Task.sleep(for: Self.pollInterval)
        }
    }

    private func send(_ lines: [LogLine], id: String?, _ channel: AgentChannel) -> Bool {
        for line in lines {
            var event = Self.json(line)
            if case var .object(fields) = event {
                fields["event"] = "line"
                event = .object(fields)
            }
            if !channel.send(.success(event, id: id)) { return false }
        }
        return true
    }

    /// The last record of a stream: the Run's final state, and its result as the exit code.
    private func end(_ run: Run, id: String?, _ channel: AgentChannel) {
        let exit = run.state.agentExit
        let data: JSONValue = ["event": "run-ended", "run": Self.json(run), "exitCode": .number(Double(exit))]
        channel.send(AgentResponse(id: id, ok: exit == 0, data: data, exit: Int32(exit)))
    }

    static func json(_ line: LogLine) -> JSONValue {
        ["id": .number(Double(line.id)), "level": JSONValue(line.level?.agentName), "text": .string(line.text)]
    }
}

extension LogLevel {
    var agentName: String {
        switch self {
        case .debug: "debug"
        case .info: "info"
        case .warning: "warning"
        case .error: "error"
        }
    }
}
