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

    @Test func bootingASimulatorOpensItsWindow() async {
        let tools = ScriptedTools(["xcrun simctl boot U1": ""])
        _ = await service(tools).perform(.boot, on: simulator(.shutdown))
        #expect(runner.requests.first?.executable == "/usr/bin/open")
        #expect(runner.requests.first?.arguments.suffix(2) == ["-CurrentDeviceUDID", "U1"])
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

    @Test func showingARunningEmulatorActivatesTheProcessThatOwnsItsSerial() async throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for (file, text) in [
            "pid_11.ini": "port.serial=5556\n",
            "pid_22.ini": "port.serial=5554\ncmdline=\"qemu\" \"-avd\" \"Pixel\"\n",
            "pid_33.ini": "port.serial=5558\ncmdline=\"qemu\" \"-qt-hide-window\"\n",
            "notes.txt": "port.serial=5554\n",
        ] {
            try text.write(to: directory.appending(path: file), atomically: true, encoding: .utf8)
        }
        var activated: [pid_t] = []
        var service = service(ScriptedTools([:]))
        service.emulatorWindow = EmulatorWindow(directory: directory) { activated.append($0); return true }

        let shown = await service.show(emulator(serial: "emulator-5554"))
        #expect(throws: Never.self) { try shown.get() }
        for serial in ["emulator-5558", "emulator-5560", nil] {
            let failed = await service.show(emulator(serial: serial))
            #expect(throws: ToolError.self) { try failed.get() }
        }
        #expect(activated == [22])

        service.emulatorWindow.activate = { _ in false }
        let refused = await service.show(emulator(serial: "emulator-5554"))
        #expect(throws: ToolError.self) { try refused.get() }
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
}
