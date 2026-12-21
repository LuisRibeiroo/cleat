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
}

@MainActor
struct DeviceToolTests {
    private func device(_ platform: Device.Platform, _ kind: Device.Kind) -> Device {
        Device(id: "d", toolID: "ID", name: "Phone/1", platform: platform, kind: kind, state: .booted)
    }

    @Test func readsMdnsServices() {
        let services = WirelessService.parse("""
            List of discovered mdns services
            adb-R5CT-abc\t_adb-tls-pairing._tcp\t192.168.1.5:37000
            adb-R5CT-abc\t_adb-tls-connect._tcp.\t192.168.1.5:41000
            """)
        #expect(services.map(\.address) == ["192.168.1.5:37000", "192.168.1.5:41000"])
        #expect(services.map(\.isPairing) == [true, false])
    }

    @Test func adbConnectFailureIsAnErrorEvenWithExitZero() async {
        let tools = ScriptedTools([
            "adb connect 1:2": "failed to connect to 1:2\n",
            "adb connect 3:4": "already connected to 3:4\n",
        ])
        let service = WirelessService(tools: tools)
        #expect(await service.connect(address: "1:2") == .failure(.failed(message: "failed to connect to 1:2\n".trimmed, exitCode: 0)))
        #expect((try? await service.connect(address: "3:4").get()) != nil)
    }

    @Test func tellsSimulatorAndPhoneAppsApart() {
        let folder = TemporaryFolder([
            "Phone.app/Info.plist": "<plist version=\"1.0\"><dict><key>CFBundleSupportedPlatforms</key><array><string>iPhoneOS</string></array></dict></plist>",
            "Sim.app/Info.plist": "<plist version=\"1.0\"><dict><key>CFBundleSupportedPlatforms</key><array><string>iPhoneSimulator</string></array></dict></plist>",
        ])
        let phone = ArtifactReader.artifact(at: "\(folder.path)/Phone.app/")
        let simulator = ArtifactReader.artifact(at: "\(folder.path)/Sim.app")
        #expect(phone?.kind == .deviceApp)
        #expect(simulator?.kind == .simulatorApp)
        #expect(phone?.supports(device(.ios, .physical)) == true)
        #expect(phone?.supports(device(.ios, .simulator)) == false)
        #expect(simulator?.supports(device(.ios, .simulator)) == true)
        #expect(simulator?.supports(device(.android, .emulator)) == false)
    }

    @Test func parsesAppLists() throws {
        #expect(AppService.parsePackages("package:com.a\nother\npackage:com.b\n").map(\.id) == ["com.a", "com.b"])
        let plist = #"{ "com.x" = { ApplicationType = User; CFBundleDisplayName = "X App"; }; "com.apple.y" = { ApplicationType = System; }; }"#
        #expect(try AppService.parseSimulatorApps(Data(plist.utf8)) == [InstalledApp(id: "com.x", name: "X App")])
        let json = #"{"result": {"apps": [{"bundleIdentifier": "com.z", "name": "Z"}]}}"#
        #expect(try AppService.parsePhoneApps(Data(json.utf8)) == [InstalledApp(id: "com.z", name: "Z")])
    }

    @Test func deepLinksGoThroughTheDeviceShellQuoted() async {
        let tools = ScriptedTools([
            "adb -s ID shell am start -a android.intent.action.VIEW -d 'x://a?b=1&c=2'": "Error: no activity\n",
        ])
        let service = AppService(
            tools: tools, runner: ProcessRunner(),
            settings: SettingsRepository(directory: TemporaryFolder().url))
        let result = await service.open("x://a?b=1&c=2", on: device(.android, .emulator))
        #expect(tools.calls.count == 1)
        #expect(throws: ToolError.self) { try result.get() }
    }

    @Test func keepsTheLastTwentyLinksPerProject() {
        let folder = TemporaryFolder()
        let repository = DeepLinkRepository(directory: folder.url)
        let project = UUID()
        for index in 1...25 { repository.add("x://\(index)", for: nil) }
        repository.add("x://10", for: nil)
        repository.add("y://1", for: project)
        #expect(repository.urls(for: nil).count == 20)
        #expect(repository.urls(for: nil).first == "x://10")
        #expect(DeepLinkRepository(directory: folder.url).urls(for: project) == ["y://1"])
    }

    @Test func capturesNeverOverwrite() {
        let folder = TemporaryFolder()
        let first = CaptureFile.url(in: folder.path, device: "Phone/1", extension: "png", date: .distantPast)
        folder.write("", to: first.lastPathComponent)
        let second = CaptureFile.url(in: folder.path, device: "Phone/1", extension: "png", date: .distantPast)
        #expect(first.lastPathComponent.hasPrefix("Phone-1-"))
        #expect(second != first)
    }

    @Test func recordingInterruptsAndSavesTheFile() async throws {
        let folder = TemporaryFolder()
        let tools = FakeTools()
        // Like `simctl io recordVideo`: writes the file only when interrupted.
        tools.scripts = ["recordVideo": #"for file; do :; done; trap 'echo video > "$file"; exit 0' INT; while :; do sleep 0.1; done"#]
        let repository = RecordingRepository(tools: tools, runner: ProcessRunner())
        let simulator = device(.ios, .simulator)
        try await repository.start(simulator, into: folder.path).get()
        let recording = try #require(repository.recording(on: simulator.id))
        // Give the shell time to set its trap.
        try await Task.sleep(for: .milliseconds(300))
        await repository.stop(recording)
        let file = try await #require(recording.task).value.get()
        #expect(file.pathExtension == "mp4")
        #expect(FileManager.default.fileExists(atPath: file.path))
        #expect(repository.active.isEmpty)
    }
}

struct DeviceMenuTests {
    @Test func theMenuSaysWhereADeviceIsAndHowItIsDoing() {
        var phone = Device(
            id: "P", toolID: "P", name: "Work iPhone", platform: .ios, kind: .physical,
            connection: .wifi, state: .connected, osVersion: "iOS 27.2")
        #expect(phone.runLine == "Work iPhone · iOS 27.2 · Wi-Fi")
        #expect(phone.menuStatus(progress: nil) == ("Connected", .active))
        #expect(phone.menuStatus(progress: "Restarting…") == ("Restarting…", .pending))

        phone.state = .offline
        #expect(phone.menuStatus(progress: nil) == ("Offline", .inactive))
        #expect(phone.menuAction == nil)
        #expect(phone.menuRowTap == .openCleat)

        let simulator = Device(
            id: "S", toolID: "S", name: "iPhone 17", platform: .ios, kind: .simulator,
            state: .shutdown, osVersion: "iOS 27.0")
        #expect(simulator.menuAction == .boot)
        #expect(simulator.menuRowTap == .boot)

        var running = simulator
        running.state = .booted
        #expect(running.menuAction == .shutDown)
        #expect(running.menuRowTap == .showWindow)
    }
}
