import Foundation
import Observation

/// One screen recording in progress (US-011).
@MainActor
@Observable
final class Recording: Identifiable {
    nonisolated let id = UUID()
    let device: Device
    let file: URL
    let startedAt = Date.now
    private(set) var isSaving = false

    @ObservationIgnored let process: any RunningProcess
    @ObservationIgnored var task: Task<Result<URL, ToolError>, Never>?
    /// The temporary file on an Android Device.
    @ObservationIgnored let remotePath: String?

    init(device: Device, file: URL, process: any RunningProcess, remotePath: String?) {
        self.device = device
        self.file = file
        self.process = process
        self.remotePath = remotePath
    }

    func markSaving() {
        isSaving = true
    }
}

/// The recordings in progress, one per Device.
@MainActor
@Observable
final class RecordingRepository {
    /// `screenrecord` stops by itself after this.
    static let androidLimit: Duration = .seconds(180)
    private static let finalizeTimeout: Duration = .seconds(15)

    private(set) var active: [Recording] = []
    /// Called when a recording ends, however it ends.
    @ObservationIgnored var onFinish: (@MainActor (Result<URL, ToolError>) -> Void)?

    @ObservationIgnored private var starting: Set<Device.ID> = []
    private let tools: any ToolInvoking
    private let runner: any ProcessRunning

    init(tools: any ToolInvoking, runner: any ProcessRunning) {
        self.tools = tools
        self.runner = runner
    }

    func recording(on device: Device.ID) -> Recording? {
        active.first { $0.device.id == device }
    }

    func start(_ device: Device, into folder: String) async -> Result<Void, ToolError> {
        guard recording(on: device.id) == nil, let id = device.toolID, starting.insert(device.id).inserted else {
            return .failure(.launch("\(device.name) cannot be recorded now."))
        }
        defer { starting.remove(device.id) }
        let file = CaptureFile.url(in: folder, device: device.name, extension: "mp4")
        let remote = device.platform == .android ? "/sdcard/cleat-\(UUID().uuidString.prefix(8)).mp4" : nil
        let arguments = Self.arguments(for: device, id: id, file: file, remotePath: remote)
        let tool: Tool = device.platform == .android ? .adb : .xcrun
        return await tools.request(tool, arguments, in: nil).flatMap { request in
            do throws(ProcessError) {
                try? FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
                let recording = Recording(
                    device: device, file: file, process: try runner.spawn(request), remotePath: remote)
                recording.task = Task { await follow(recording) }
                active.append(recording)
                return .success(())
            } catch {
                return .failure(ToolError(error))
            }
        }
    }

    static func arguments(for device: Device, id: String, file: URL, remotePath: String?) -> [String] {
        if let remotePath { return ["-s", id, "shell", "screenrecord", remotePath] }
        return device.kind == .physical
            ? ["devicectl", "device", "capture", "screen-record", "--device", id, "--destination", file.path]
            : ["simctl", "io", id, "recordVideo", file.path]
    }

    /// Asks the recorder to finish, so the file is playable.
    func stop(_ recording: Recording) async {
        guard !recording.isSaving else {
            _ = await recording.task?.value
            return
        }
        recording.markSaving()
        if let remote = recording.remotePath, let serial = recording.device.toolID {
            // Interrupting `adb` would not reach the recorder on the Device.
            _ = await tools.run(.adb, ["-s", serial, "shell", "pkill", "-INT", "-f", remote])
        } else {
            recording.process.interrupt()
        }
        let timeout = Task {
            guard (try? await Task.sleep(for: Self.finalizeTimeout)) != nil else { return }
            await recording.process.stop(grace: .seconds(1))
        }
        _ = await recording.task?.value
        timeout.cancel()
    }

    func stopAll() async {
        for recording in active { await stop(recording) }
    }

    private func follow(_ recording: Recording) async -> Result<URL, ToolError> {
        var errors = Data()
        for await chunk in recording.process.output where chunk.channel == .standardError {
            errors.append(chunk.data)
        }
        _ = await recording.process.waitForExit()
        recording.markSaving()
        let result = await save(recording, errors: String(decoding: errors, as: UTF8.self))
        active.removeAll { $0.id == recording.id }
        onFinish?(result)
        return result
    }

    private func save(_ recording: Recording, errors: String) async -> Result<URL, ToolError> {
        if let remote = recording.remotePath, let serial = recording.device.toolID {
            let pulled = await tools.run(.adb, ["-s", serial, "pull", remote, recording.file.path],
                                         timeout: .seconds(120))
            _ = await tools.run(.adb, ["-s", serial, "shell", "rm", "-f", remote])
            if case let .failure(error) = pulled { return .failure(error) }
        }
        let size = (try? FileManager.default.attributesOfItem(atPath: recording.file.path))?[.size] as? Int
        guard let size, size > 0 else {
            return .failure(.failed(message: errors.trimmed.isEmpty ? "No video was recorded." : errors.trimmed,
                                    exitCode: 1))
        }
        return .success(recording.file)
    }
}
