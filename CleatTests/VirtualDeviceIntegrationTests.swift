import Foundation
import Testing
@testable import Cleat

/// Drives the real tools. It creates its own `cleat-tmp-*` Virtual Devices and touches no other.
///
///     TEST_RUNNER_CLEAT_INTEGRATION=1 xcodebuild test -scheme Cleat -destination 'platform=macOS' \
///       -only-testing:CleatTests/VirtualDeviceIntegrationTests
@MainActor
@Suite(.enabled(if: ProcessInfo.processInfo.environment["CLEAT_INTEGRATION"] == "1"), .serialized)
struct VirtualDeviceIntegrationTests {
    private let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private let runner = ProcessRunner()
    private let name = "cleat-tmp-\(UUID().uuidString.prefix(6))"

    private func environment() async -> (VirtualDeviceService, DeviceRepository, AppSettings) {
        let shell = ShellEnvironmentService(runner: runner)
        let detector = ToolDetectionService(
            appEnvironment: ProcessInfo.processInfo.environment,
            shellEnvironment: { await shell.environment() },
            commandOutput: { [runner] path, arguments in
                let output = try? await runner.run(
                    ProcessRequest(executable: path, arguments: arguments), timeout: .seconds(15))
                return output?.isSuccess == true ? output?.text.trimmed : nil
            })
        let settings = SettingsRepository(directory: directory)
        let found = await detector.detect()
        _ = settings.save(AppSettings(toolPaths: found.mapValues(\.path)))
        let tools = ToolInvoker(settings: settings, runner: runner, shell: shell, alerts: ToolAlerts())
        let service = VirtualDeviceService(tools: tools, runner: runner, logDirectory: directory)
        let repository = DeviceRepository(
            sources: [SimulatorSource(tools: tools), AndroidSource(tools: tools, catalog: AvdCatalog())],
            directory: directory)
        return (service, repository, settings.settings)
    }

    private func find(_ repository: DeviceRepository) async -> Device? {
        await repository.refresh()
        return repository.devices.first { $0.name == name || $0.avdName == name }
            ?? repository.devices.first { $0.name == name.replacingOccurrences(of: "_", with: " ") }
    }

    private func perform(_ action: DeviceAction, _ service: VirtualDeviceService, _ repository: DeviceRepository)
        async throws {
        let device = try #require(await find(repository))
        try await service.perform(action, on: device).get()
    }

    @Test func simulatorLifecycle() async throws {
        let (service, repository, _) = await environment()
        let runtime = try #require(try await service.runtimes().get().max {
            $0.supportedDeviceTypes.count < $1.supportedDeviceTypes.count
        })
        let type = try #require(runtime.supportedDeviceTypes.first { $0.name.hasPrefix("iPhone") })
        try await service.createSimulator(name: name, deviceType: type.id, runtime: runtime.id).get()
        do {
            try await perform(.boot, service, repository)
            #expect(await find(repository)?.state == .booted)
            try await perform(.wipe, service, repository)
            #expect(await find(repository)?.state == .shutdown)
            try await perform(.delete, service, repository)
        } catch {
            try? await perform(.delete, service, repository)
            throw error
        }
        #expect(await find(repository) == nil)
    }

    @Test(.timeLimit(.minutes(8))) func emulatorLifecycle() async throws {
        let (service, repository, settings) = await environment()
        let sdk = try #require(settings.path(.androidSDK))
        let image = try #require(SystemImageCatalog.images(inSDK: sdk).first)
        let profiles = try await service.deviceProfiles().get()
        let profile = try #require(profiles.last { $0.hasPrefix("pixel_") })
        try await service.createEmulator(name: name, profile: profile, image: image).get()
        do {
            try await perform(.boot, service, repository)
            #expect(await find(repository)?.state == .booted)
            try await perform(.shutDown, service, repository)
            #expect(await find(repository)?.state == .shutdown)
            try await perform(.delete, service, repository)
        } catch {
            try? await perform(.shutDown, service, repository)
            try? await perform(.delete, service, repository)
            throw error
        }
        #expect(await find(repository) == nil)
    }
}
