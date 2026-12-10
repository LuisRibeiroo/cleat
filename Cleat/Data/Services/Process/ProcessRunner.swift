import Foundation

protocol ProcessRunning: Sendable {
    /// Runs to completion. A non-zero exit code is a normal result, not an error.
    func run(_ request: ProcessRequest, timeout: Duration?) async throws(ProcessError) -> ProcessOutput
    /// Starts a long-running child whose output the caller consumes.
    func spawn(_ request: ProcessRequest) throws(ProcessError) -> any RunningProcess
    /// Starts a process that outlives Cleat, writing its output to `logFile`.
    func spawnDetached(_ request: ProcessRequest, logFile: String) throws(ProcessError) -> pid_t
}

struct ProcessRunner: ProcessRunning {
    private static let timeoutGrace: Duration = .seconds(1)

    func spawn(_ request: ProcessRequest) throws(ProcessError) -> any RunningProcess {
        try ChildProcess.spawn(request)
    }

    func spawnDetached(_ request: ProcessRequest, logFile: String) throws(ProcessError) -> pid_t {
        let pid = try PosixSpawn.spawn(request, grouping: .detached, streams: .logFile(logFile))
        Thread.detachNewThread { _ = PosixSpawn.waitForExit(of: pid) }
        return pid
    }

    func run(_ request: ProcessRequest, timeout: Duration?) async throws(ProcessError) -> ProcessOutput {
        let child = try ChildProcess.spawn(request)
        child.closeInput()
        let watchdog = timeout.map { limit in
            Task {
                guard (try? await Task.sleep(for: limit)) != nil else { return false }
                await child.stop(grace: Self.timeoutGrace)
                return true
            }
        }
        var result = await withTaskCancellationHandler {
            await Self.collect(child)
        } onCancel: {
            Task { await child.stop(grace: Self.timeoutGrace) }
        }
        result.exitCode = await child.waitForExit()
        watchdog?.cancel()
        if Task.isCancelled { throw .cancelled }
        if await watchdog?.value == true { throw .timedOut(executable: request.executable) }
        return result
    }

    private static func collect(_ child: ChildProcess) async -> ProcessOutput {
        var result = ProcessOutput(exitCode: -1)
        for await chunk in child.output {
            switch chunk.channel {
            case .standardOutput: result.standardOutput.append(chunk.data)
            case .standardError: result.standardError.append(chunk.data)
            }
        }
        return result
    }
}
