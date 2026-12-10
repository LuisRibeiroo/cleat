import Foundation
import Testing
@testable import Cleat

private final class RecordingRunner: ProcessRunning, @unchecked Sendable {
    var requests: [ProcessRequest] = []
    var detached: [ProcessRequest] = []

    func run(_ request: ProcessRequest, timeout: Duration?) async throws(ProcessError) -> ProcessOutput {
        requests.append(request)
        return ProcessOutput(exitCode: 0)
    }

    func spawn(_ request: ProcessRequest) throws(ProcessError) -> any RunningProcess {
        throw .cancelled
    }

    func spawnDetached(_ request: ProcessRequest, logFile: String) throws(ProcessError) -> pid_t {
        detached.append(request)
        return 4242
    }
}

private func simulator(_ state: Device.State) -> Device {
    Device(id: "U1", toolID: "U1", name: "Sim", platform: .ios, kind: .simulator, state: state)
}

private func emulator(serial: String?) -> Device {
    Device(id: "avd:Pixel", toolID: serial, name: "Pixel", platform: .android, kind: .emulator,
           state: serial == nil ? .shutdown : .booted, avdName: "Pixel")
}

@MainActor
struct VirtualDeviceServiceTests {
    private let runner = RecordingRunner()
    private let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

    private func service(
        _ tools: ScriptedTools, alive: Bool = true, apps: Set<String> = ["/Xcode/Contents/Developer/Applications/Simulator.app"]
    ) -> VirtualDeviceService {
        tools.environment = ["DEVELOPER_DIR": "/Xcode/Contents/Developer"]
        return VirtualDeviceService(
            tools: tools, runner: runner, logDirectory: directory,
            pollInterval: .milliseconds(5), bootTimeout: .seconds(1), isAlive: { _ in alive },
            fileSystem: FileSystem(isDirectory: { apps.contains($0) }, isExecutable: { _ in true }))
    }

    @Test func wipingABootedSimulatorShutsItDownFirst() async {
        let tools = ScriptedTools(["xcrun simctl shutdown U1": "", "xcrun simctl erase U1": ""])
        let result = await service(tools).perform(.wipe, on: simulator(.booted))
        #expect(throws: Never.self) { try result.get() }
        #expect(tools.calls == ["xcrun simctl shutdown U1", "xcrun simctl erase U1"])
    }

    @Test func bootingASimulatorOpensItsWindow() async {
        let tools = ScriptedTools(["xcrun simctl boot U1": ""])
        _ = await service(tools).perform(.boot, on: simulator(.shutdown))
        #expect(runner.requests.first?.executable == "/usr/bin/open")
        #expect(runner.requests.first?.arguments.suffix(2) == ["-CurrentDeviceUDID", "U1"])
    }

    @Test func xcode27ShowsSimulatorsInDeviceHub() async {
        let tools = ScriptedTools(["xcrun simctl boot U1": ""])
        let hub = "/Xcode/Contents/Applications/DeviceHub.app"
        _ = await service(tools, apps: [hub]).perform(.boot, on: simulator(.shutdown))
        #expect(runner.requests.first?.arguments == ["-a", hub])
    }

    @Test func simulatorFailuresKeepTheToolMessage() async {
        let result = await service(ScriptedTools([:])).perform(.delete, on: simulator(.shutdown))
        #expect(throws: ToolError.failed(message: "boom: xcrun simctl delete U1", exitCode: 1)) { try result.get() }
    }

    @Test(arguments: [
        (DeviceAction.boot, ["-avd", "Pixel"]),
        (.coldBoot, ["-avd", "Pixel", "-no-snapshot-load"]),
        (.wipe, ["-avd", "Pixel", "-wipe-data"]),
    ])
    func emulatorIsStartedDetached(action: DeviceAction, arguments: [String]) async {
        let tools = ScriptedTools([
            "adb devices -l": "List of devices attached\nemulator-5554 device\n",
            "adb -s emulator-5554 emu avd name": "Pixel\nOK\n",
        ])
        let result = await service(tools).perform(action, on: emulator(serial: nil))
        #expect(throws: Never.self) { try result.get() }
        #expect(runner.detached.map(\.arguments) == [arguments])
    }

    @Test func emulatorThatExitsEarlyReportsAFailure() async {
        let tools = ScriptedTools(["adb devices -l": "List of devices attached\n"])
        let result = await service(tools, alive: false).perform(.boot, on: emulator(serial: nil))
        #expect(throws: ToolError.self) { try result.get() }
    }

    @Test func deletingARunningEmulatorShutsItDownFirst() async {
        let tools = ScriptedTools([
            "adb -s emulator-5554 emu kill": "OK",
            "adb devices -l": "List of devices attached\n",
            "avdmanager delete avd -n Pixel": "",
        ])
        let result = await service(tools).perform(.delete, on: emulator(serial: "emulator-5554"))
        #expect(throws: Never.self) { try result.get() }
        #expect(tools.calls == ["adb -s emulator-5554 emu kill", "adb devices -l", "avdmanager delete avd -n Pixel"])
    }

    @Test func actionsDependOnKindAndState() {
        #expect(DeviceAction.available(for: simulator(.shutdown)) == [.boot, .wipe, .delete])
        #expect(DeviceAction.available(for: simulator(.booted)) == [.shutDown, .wipe, .delete])
        #expect(DeviceAction.available(for: emulator(serial: nil)) == [.boot, .coldBoot, .wipe, .delete])
        var phone = simulator(.connected)
        phone.kind = .physical
        #expect(DeviceAction.available(for: phone).isEmpty)
    }

    @Test func destructiveActionsWaitForConfirmation() async {
        let tools = ScriptedTools([:])
        let repository = DeviceRepository(sources: [], directory: directory)
        let model = DeviceActionsViewModel(service: service(tools), repository: repository)
        await model.request(.delete, on: simulator(.shutdown))
        #expect(model.confirmation?.action == .delete)
        #expect(tools.calls.isEmpty)
        await model.confirm(model.confirmation!)
        #expect(tools.calls == ["xcrun simctl delete U1"])
        #expect(model.error(for: "U1") != nil)
    }

    @Test func defaultsToTheNewestPlainPixel() {
        let profiles = ["pixel_xl", "pixel_9", "pixel_10", "pixel_10_pro", "tv_1080p"]
        #expect(CreateEmulatorViewModel.defaultProfile(in: profiles) == "pixel_10")
        #expect(CreateEmulatorViewModel.defaultProfile(in: ["tv_1080p"]) == "tv_1080p")
    }

    @Test func systemImagesAreFilteredByArchitecture() throws {
        for path in ["android-35/google_apis/x86_64", "android-36/google_apis_playstore/arm64-v8a",
                     "android-34/default/arm64-v8a"] {
            try FileManager.default.createDirectory(
                at: directory.appending(path: "system-images/\(path)"), withIntermediateDirectories: true)
        }
        let images = SystemImageCatalog.images(inSDK: directory.path, abi: "arm64-v8a")
        #expect(images.map(\.id) == [
            "system-images;android-36;google_apis_playstore;arm64-v8a",
            "system-images;android-34;default;arm64-v8a",
        ])
    }
}
