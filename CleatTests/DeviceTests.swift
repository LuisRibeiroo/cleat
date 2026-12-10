import Foundation
import Testing
@testable import Cleat

struct DeviceParserTests {
    @Test func simctlListsAvailableIOSSimulatorsNewestFirst() throws {
        let devices = try SimctlParser.simulators(from: Data(Fixtures.simctl.utf8))
        #expect(devices.map(\.name) == ["iPhone Duo", "iPhone 17"])
        #expect(devices.map(\.osVersion) == ["iOS 27.2", "iOS 27.0"])
        #expect(devices.map(\.state) == [.booted, .shutdown])
    }

    @Test func simctlReadsRuntimesWithTheirDeviceTypes() throws {
        let runtimes = try SimctlParser.runtimes(from: Data(Fixtures.simctl.utf8))
        #expect(runtimes.map(\.version) == ["27.2", "27.0"])
        #expect(runtimes.first?.supportedDeviceTypes.map(\.name) == ["iPhone Duo"])
    }

    @Test func devicectlKeepsPhysicalDevicesFromBothSchemas() throws {
        let devices = try DevicectlParser.devices(from: Data(Fixtures.devicectl.utf8))
        #expect(devices.map(\.name) == ["My iPhone", "Old iPad"])
        #expect(devices.map(\.connection) == [.wifi, .usb])
        #expect(devices.map(\.state) == [.connected, .unavailable])
        #expect(devices.map(\.osVersion) == ["iOS 27.2.1", "iOS 26.1"])
        #expect(devices.first?.toolID == "0000-PHONE")
    }

    @Test(arguments: ["", "not json", "{}"])
    func malformedOutputIsAnError(text: String) {
        #expect(throws: ToolError.self) { try SimctlParser.simulators(from: Data(text.utf8)) }
        #expect(throws: ToolError.self) { try DevicectlParser.devices(from: Data(text.utf8)) }
    }

    @Test func adbSkipsDaemonNoticesAndReadsConnections() {
        let entries = AdbParser.devices(from: Fixtures.adbDevices)
        #expect(entries.map(\.serial) == ["R5CT00000AA", "192.168.1.20:37099", "emulator-5554", "ZZZ999"])
        #expect(entries.map(\.connection) == [.usb, .wifi, .usb, .usb])
        #expect(entries.map(\.deviceState) == [.connected, .connected, .booted, .unauthorized])
        #expect(entries.first?.model == "Galaxy S23")
    }

    @Test func adbWithoutAHeaderHasNoDevices() {
        #expect(AdbParser.devices(from: "error: cannot connect").isEmpty)
    }

    @Test func mdnsSerialIsWiFi() {
        let entry = AdbEntry(serial: "adb-X1-abc._adb-tls-connect._tcp", state: "device")
        #expect(entry.connection == .wifi)
    }

    @Test func avdOutputs() {
        #expect(AvdParser.names(from: Fixtures.avdList) == ["Pixel_10_Pro", "Tablet_API_36"])
        #expect(AdbParser.avdName(from: Fixtures.avdName) == "Pixel_10_Pro")
    }
}

/// Answers tool calls from a table keyed by the tool and its arguments.
@MainActor
final class ScriptedTools: ToolInvoking {
    var outputs: [String: String]
    var environment: [String: String] = [:]
    private(set) var calls: [String] = []

    init(_ outputs: [String: String]) {
        self.outputs = outputs
    }

    func request(_ tool: Tool, _ arguments: [String], in directory: String?) async -> Result<ProcessRequest, ToolError> {
        .success(ProcessRequest(
            executable: "/\(tool)", arguments: arguments, environment: environment, workingDirectory: directory))
    }

    func run(_ tool: Tool, _ arguments: [String], in directory: String?, timeout: Duration?)
        async -> Result<ProcessOutput, ToolError> {
        let call = ([String(describing: tool)] + arguments).joined(separator: " ")
        calls.append(call)
        guard let text = outputs[call] else { return .failure(.failed(message: "boom: \(call)", exitCode: 1)) }
        return .success(ProcessOutput(exitCode: 0, standardOutput: Data(text.utf8)))
    }
}

@MainActor
struct DeviceRepositoryTests {
    private let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

    private var android: ScriptedTools {
        ScriptedTools([
            "adb devices -l": Fixtures.adbDevices,
            "emulator -list-avds": Fixtures.avdList,
            "adb -s emulator-5554 emu avd name": Fixtures.avdName,
            "adb -s emulator-5554 shell getprop ro.build.version.release": "16\n",
        ])
    }

    private func repository(_ tools: ScriptedTools) -> DeviceRepository {
        DeviceRepository(
            sources: [SimulatorSource(tools: tools),
                      AndroidSource(tools: tools, catalog: AvdCatalog(directory: directory))],
            directory: directory)
    }

    @Test func matchesRunningEmulatorsAndKeepsOtherSourcesWhenOneFails() async {
        let repository = repository(android)
        await repository.refresh()
        #expect(repository.failures.keys.sorted() == ["Simulators"])
        let emulators = repository.devices.filter { $0.kind == .emulator }
        #expect(emulators.map(\.name) == ["Pixel 10 Pro", "Tablet API 36"])
        #expect(emulators.map(\.toolID) == ["emulator-5554", nil])
        #expect(emulators.map(\.state) == [.booted, .shutdown])
        #expect(emulators.first?.osVersion == "Android 16")
    }

    @Test func oneHandsetOverTwoConnectionsIsTwoDevices() async {
        let repository = repository(android)
        await repository.refresh()
        let phones = repository.devices.filter { $0.name == "Galaxy S23" }
        #expect(phones.map(\.connection) == [.usb, .wifi])
    }

    @Test func showsTheCachedListBeforeRefreshing() async {
        await repository(android).refresh()
        #expect(!repository(ScriptedTools([:])).devices.isEmpty)
    }

    @Test func groupsByPlatformThenKind() async {
        let repository = repository(android)
        await repository.refresh()
        let groups = DevicesViewModel.group(repository.devices)
        #expect(groups.map(\.title) == ["Android · Physical Devices", "Android · Emulators"])
    }
}
