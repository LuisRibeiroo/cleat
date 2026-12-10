import Foundation
import Testing
@testable import Cleat

/// Captures, installs, launches and deep links on booted `cleat-tmp-*` Virtual Devices. It refuses
/// any other Device.
///
///     TEST_RUNNER_CLEAT_INTEGRATION=1 TEST_RUNNER_CLEAT_APK=<apk> TEST_RUNNER_CLEAT_APP=<simulator .app> \
///       xcodebuild test -scheme Cleat -destination 'platform=macOS' \
///       -only-testing:CleatTests/DeviceToolIntegrationTests
@MainActor
@Suite(.enabled(if: ProcessInfo.processInfo.environment["CLEAT_INTEGRATION"] == "1"), .serialized)
struct DeviceToolIntegrationTests {
    private func temporaryDevice(_ platform: Device.Platform, _ environment: IntegrationTools) async throws -> Device {
        let repository = environment.devices()
        await repository.refresh()
        return try #require(repository.devices.first {
            $0.platform == platform && $0.isReady
                && ($0.avdName ?? $0.name).replacingOccurrences(of: " ", with: "_").hasPrefix("cleat-tmp")
        })
    }

    private func exercise(_ device: Device, build: String, environment: IntegrationTools) async throws {
        let folder = environment.directory.appending(path: "captures").path
        defer { try? FileManager.default.removeItem(at: environment.directory) }

        let png = try await ScreenshotService(tools: environment.tools).capture(device, into: folder).get()
        #expect(try Data(contentsOf: png).starts(with: [0x89, 0x50, 0x4E, 0x47]))

        let recordings = RecordingRepository(tools: environment.tools, runner: environment.runner)
        try await recordings.start(device, into: folder).get()
        let recording = try #require(recordings.recording(on: device.id))
        try await Task.sleep(for: .seconds(4))
        await recordings.stop(recording)
        let video = try await #require(recording.task).value.get()
        // An unfinished file has no `moov` index and does not play.
        #expect(try Data(contentsOf: video).range(of: Data("moov".utf8)) != nil)

        let apps = AppService(tools: environment.tools, runner: environment.runner, settings: environment.settings)
        let artifact = try #require(ArtifactReader.artifact(at: build))
        try await apps.install(artifact, on: device).get()
        let reader = ArtifactReader(
            tools: environment.tools, runner: environment.runner, settings: environment.settings)
        let appID = try #require(await reader.appID(of: artifact))
        #expect(try await apps.apps(on: device).get().contains { $0.id == appID })
        try await apps.launch(appID, on: device).get()
        try await apps.open("https://example.com/?a=1&b=2", on: device).get()
        let unknown = await apps.open("cleatnope://x", on: device)
        #expect(throws: ToolError.self) { try unknown.get() }
    }

    @Test(.timeLimit(.minutes(3))) func simulator() async throws {
        let environment = await IntegrationTools()
        let build = try #require(ProcessInfo.processInfo.environment["CLEAT_APP"])
        try await exercise(temporaryDevice(.ios, environment), build: build, environment: environment)
    }

    @Test(.timeLimit(.minutes(3))) func emulator() async throws {
        let environment = await IntegrationTools()
        let build = try #require(ProcessInfo.processInfo.environment["CLEAT_APK"])
        try await exercise(temporaryDevice(.android, environment), build: build, environment: environment)
    }

    /// Needs the builds already installed, as the tests above leave them.
    private func readLogs(_ device: Device, appID: String, environment: IntegrationTools) async throws {
        let logs = LogRepository(settings: environment.settings)
        let repository = DeviceLogRepository(
            logs: logs, runner: environment.runner, driver: DeviceLogDriver(tools: environment.tools))
        let apps = AppService(tools: environment.tools, runner: environment.runner, settings: environment.settings)
        let app = repository.open(.app(id: appID, name: appID), on: device)
        let whole = repository.open(.wholeDevice, on: device)
        try await Task.sleep(for: .seconds(3))
        try await apps.launch(appID, on: device).get()
        try await Task.sleep(for: .seconds(8))
        for stream in [app, whole] {
            let text = stream.buffer.lines.map(\.text)
            print("LOGS \(stream.title): \(text.count) lines, first \(text.prefix(3))")
            #expect(text.count > 1)
            #expect(!stream.isStopped)
        }
        await repository.stopAll()
        #expect(app.isStopped && whole.isStopped)
    }

    @Test(.timeLimit(.minutes(2))) func simulatorLogs() async throws {
        let environment = await IntegrationTools()
        let device = try await temporaryDevice(.ios, environment)
        try await readLogs(device, appID: "com.example.sampleApp", environment: environment)
    }

    @Test(.timeLimit(.minutes(2))) func emulatorLogs() async throws {
        let environment = await IntegrationTools()
        let device = try await temporaryDevice(.android, environment)
        try await readLogs(device, appID: "com.example.nativeapp", environment: environment)
    }

    @Test(.timeLimit(.minutes(2))) func flutterLogs() async throws {
        let environment = await IntegrationTools()
        let device = try await temporaryDevice(.ios, environment)
        let path = try #require(ProcessInfo.processInfo.environment["CLEAT_FLUTTER_PROJECT"])
        let logs = LogRepository(settings: environment.settings)
        let repository = DeviceLogRepository(
            logs: logs, runner: environment.runner, driver: DeviceLogDriver(tools: environment.tools))
        let stream = repository.open(.flutter(Project(path: path)), on: device)
        try await Task.sleep(for: .seconds(25))
        print("LOGS flutter: \(stream.buffer.lines.map(\.text).prefix(5))")
        #expect(!stream.isStopped)
        await repository.stopAll()
    }

    @Test func wirelessFailuresAreReported() async throws {
        let environment = await IntegrationTools()
        let service = WirelessService(tools: environment.tools)
        _ = try await service.services().get()
        let refused = await service.connect(address: "127.0.0.1:1")
        #expect(throws: ToolError.self) { try refused.get() }
    }
}
