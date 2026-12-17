import Foundation

/// The Log Streams of Devices, without a Run.
@MainActor
final class DeviceLogRepository {
    private struct Key: Hashable {
        var device: Device.ID
        var source: DeviceLogSource
    }

    private var sessions: [Key: RunSession] = [:]
    private var tasks: [Key: Task<Void, Never>] = [:]
    private let logs: LogRepository
    private let runner: any ProcessRunning
    private let driver: DeviceLogDriver

    init(logs: LogRepository, runner: any ProcessRunning, driver: DeviceLogDriver) {
        self.logs = logs
        self.runner = runner
        self.driver = driver
    }

    /// The same source of the same Device is selected, not opened twice. `projectID` is the Project
    /// whose app `source` reads, when there is one.
    @discardableResult
    func open(_ source: DeviceLogSource, on device: Device, of projectID: Project.ID? = nil) -> LogStream {
        let key = Key(device: device.id, source: source)
        if let session = sessions[key], !session.stream.isStopped, logs.stream(session.stream.id) != nil {
            logs.reveal(session.stream.id)
            return session.stream
        }
        let stream = logs.open(
            title: source.title, detail: device.name, format: DeviceLogDriver.format(for: source, on: device),
            fileFolder: "\(LogFileStore.devicesFolder)/\(LogFileStore.folderName(device.name))",
            origin: Self.origin(of: source, on: device, projectID: projectID))
        let session = RunSession(stream: stream, runner: runner, records: nil)
        sessions[key] = session
        let task = Task { [driver] in
            do throws(RunFailure) {
                try await driver.drive(source, on: device, session: session)
            } catch {
                if !session.isStopping { stream.note(error.message, level: .error) }
            }
            stream.markStopped()
        }
        tasks[key] = task
        stream.stopSource = { [weak self] in await self?.stop(key) }
        return stream
    }

    private static func origin(of source: DeviceLogSource, on device: Device, projectID: Project.ID?) -> LogOrigin {
        switch source {
        case .wholeDevice: LogOrigin(projectID: nil, device: device, name: source.title)
        // Under its Project the name is already on screen, so the app ID tells it apart.
        case let .app(id, name): LogOrigin(projectID: projectID, device: device, name: projectID == nil ? name : id)
        case let .flutter(project): LogOrigin(projectID: project.id, device: device, name: "flutter logs")
        }
    }

    var isStreaming: Bool { sessions.values.contains { !$0.stream.isStopped } }

    func stopAll() async {
        for key in sessions.keys { await stop(key) }
    }

    private func stop(_ key: Key) async {
        guard let session = sessions.removeValue(forKey: key) else { return }
        let task = tasks.removeValue(forKey: key)
        await session.stop()
        await task?.value
    }
}
