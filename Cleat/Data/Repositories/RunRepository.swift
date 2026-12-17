import Foundation
import Observation

/// The Runs of this app session, and the processes a previous one left behind.
@MainActor
@Observable
final class RunRepository {
    private(set) var runs: [Run] = []
    /// Processes of Runs that outlived a previous session, e.g. after a crash.
    private(set) var leftovers: [RunRecord]

    private let logs: LogRepository
    private let runner: any ProcessRunning
    private let records: RunRecordStore
    private let drivers: RunDrivers
    private let arguments: RunArgumentsRepository

    init(
        logs: LogRepository, runner: any ProcessRunning, records: RunRecordStore, drivers: RunDrivers,
        arguments: RunArgumentsRepository
    ) {
        self.arguments = arguments
        self.logs = logs
        self.runner = runner
        self.records = records
        self.drivers = drivers
        leftovers = records.leftovers()
    }

    var active: [Run] { runs.filter(\.state.isActive) }

    @discardableResult
    func start(_ configuration: RunConfiguration, of project: Project, on device: Device?) -> Run {
        let isAndroid = if case .android = configuration.kind { true } else { false }
        let stream = logs.open(
            title: "\(project.name) · \(configuration.name)", detail: device?.name ?? "No Device",
            format: isAndroid ? .logcat : .plain, fileFolder: LogFileStore.folderName(project.name),
            origin: LogOrigin(projectID: project.id, device: device, name: configuration.name))
        let session = RunSession(stream: stream, runner: runner, records: records)
        let run = Run(
            project: project, configuration: configuration, device: device, session: session,
            extraArguments: extraArguments(for: configuration, of: project))
        // Closing the Log Stream ends the Run and forgets it.
        stream.stopSource = { [weak self, weak run] in
            guard let self, let run else { return }
            await stop(run)
            runs.removeAll { $0.id == run.id }
        }
        runs.append(run)
        run.task = Task { await drive(run) }
        return run
    }

    func extraArguments(for configuration: RunConfiguration, of project: Project) -> String {
        arguments.arguments(for: configuration, of: project)
    }

    func setExtraArguments(
        _ text: String, for configuration: RunConfiguration, of project: Project
    ) -> Result<Void, StoreError> {
        arguments.set(text, for: configuration, of: project)
    }

    /// SIGTERM to every process of the Run, SIGKILL after 5 s.
    func stop(_ run: Run) async {
        guard run.state.isActive else { return }
        run.isStopRequested = true
        await run.session.stop()
        await run.task?.value
    }

    /// Stops `run` and starts it again. Its Log Stream stays readable.
    @discardableResult
    func restart(_ run: Run, of project: Project) async -> Run {
        await stop(run)
        runs.removeAll { $0.id == run.id }
        let restarted = start(run.configuration, of: project, on: run.device)
        restarted.inheritedTabOrder = run.tabOrder
        return restarted
    }

    func stopAll() async {
        let stopping = active.map { run in Task { await stop(run) } }
        for task in stopping { await task.value }
    }

    func stopLeftovers() async {
        let found = leftovers
        leftovers = []
        for record in found { await records.stop(record) }
    }

    func ignoreLeftovers() {
        leftovers = []
    }

    private func drive(_ run: Run) async {
        var failure: RunFailure?
        do throws(RunFailure) {
            if let plan = run.configuration.prerequisites {
                try await TaskRunner(session: run.session, commands: drivers.commands).run(plan)
            }
            try await drivers.driver(for: run.configuration.kind).drive(run)
        } catch {
            failure = error
        }
        // Ends watchers a prerequisite left running.
        await run.session.stop()
        finish(run, failure: failure)
    }

    private func finish(_ run: Run, failure: RunFailure?) {
        if run.isStopRequested {
            run.stream.note("Stopped.")
            run.finish(.stopped(exitCode: nil))
        } else if let failure {
            run.stream.note(failure.message, level: .error)
            run.finish(.failed(message: failure.message, exitCode: failure.exitCode))
        } else {
            run.stream.note("Finished with exit code 0.")
            run.finish(.stopped(exitCode: 0))
        }
    }
}
