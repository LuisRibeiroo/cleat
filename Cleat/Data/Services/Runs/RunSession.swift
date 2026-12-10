import Foundation

/// The processes of one Run, all writing to its Log Stream.
@MainActor
final class RunSession {
    let stream: LogStream
    private let runner: any ProcessRunning
    /// `nil` for processes that are not worth offering to stop after a crash.
    private let records: RunRecordStore?
    private var processes: [pid_t: any RunningProcess] = [:]
    private var background: [Task<Void, Never>] = []
    private(set) var isStopping = false
    var grace: Duration = .seconds(5)

    init(stream: LogStream, runner: any ProcessRunning, records: RunRecordStore?) {
        self.stream = stream
        self.runner = runner
        self.records = records
    }

    /// Refuses once the Run is stopping.
    func spawn(_ request: ProcessRequest) throws(RunFailure) -> any RunningProcess {
        guard !isStopping else { throw .stopped }
        do throws(ProcessError) {
            let process = try runner.spawn(request)
            processes[process.pid] = process
            records?.add(process.pid, name: stream.title)
            return process
        } catch {
            throw RunFailure(message: ToolError(error).localizedDescription)
        }
    }

    /// Streams the output until the process ends and returns its exit code.
    func follow(_ process: any RunningProcess, transform: LogStream.Transform? = nil) async -> Int32 {
        await stream.ingest(process.output, transform: transform)
        let code = await process.waitForExit()
        processes[process.pid] = nil
        records?.remove(process.pid)
        return code
    }

    /// A step that must succeed.
    func run(_ request: ProcessRequest) async throws(RunFailure) {
        let process = try spawn(request)
        process.closeInput()
        let code = await follow(process)
        guard code == 0 else { throw Self.exited(request, code: code) }
    }

    /// A watcher that runs until the Run ends.
    func runInBackground(_ request: ProcessRequest) throws(RunFailure) {
        let process = try spawn(request)
        process.closeInput()
        background.append(Task { _ = await follow(process) })
    }

    func stop() async {
        isStopping = true
        let grace = grace
        let stopping = processes.values.map { process in Task { await process.stop(grace: grace) } }
        for task in stopping { await task.value }
        for task in background { await task.value }
    }

    static func exited(_ request: ProcessRequest, code: Int32) -> RunFailure {
        let name = (request.executable as NSString).lastPathComponent
        return RunFailure(message: "\(name) exited with code \(code).", exitCode: code)
    }
}
