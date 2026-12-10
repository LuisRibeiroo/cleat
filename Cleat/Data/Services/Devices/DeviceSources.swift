import Foundation

/// One tool's view of the Devices.
@MainActor
protocol DeviceSource {
    var title: String { get }
    func devices() async -> Result<[Device], ToolError>
}

struct SimulatorSource: DeviceSource {
    let tools: any ToolInvoking
    let title = "Simulators"

    func devices() async -> Result<[Device], ToolError> {
        await tools.run(.xcrun, ["simctl", "list", "-j"]).flatMap { output in
            Result { () throws(ToolError) in try SimctlParser.simulators(from: output.standardOutput) }
        }
    }
}

struct IPhoneSource: DeviceSource {
    let tools: any ToolInvoking
    let title = "iPhones and iPads"

    func devices() async -> Result<[Device], ToolError> {
        let file = FileManager.default.temporaryDirectory.appending(path: "cleat-devicectl-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let result = await tools.run(.xcrun, ["devicectl", "list", "devices", "--json-output", file.path])
        return result.flatMap { _ in
            Result { () throws(ToolError) in
                guard let data = try? Data(contentsOf: file) else { throw ToolError.unreadableOutput("devicectl") }
                return try DevicectlParser.devices(from: data)
            }
        }
    }
}

/// Android phones from `adb`, and every AVD, matched to its `adb` serial while running.
struct AndroidSource: DeviceSource {
    let tools: any ToolInvoking
    let catalog: AvdCatalog
    let title = "Android"

    func devices() async -> Result<[Device], ToolError> {
        let adb = await tools.run(.adb, ["devices", "-l"])
        let avds = await tools.run(.emulator, ["-list-avds"])
        // Either tool alone still gives a useful list.
        if case let .failure(error) = adb, case .failure = avds { return .failure(error) }
        let entries = (try? adb.get()).map { AdbParser.devices(from: $0.text) } ?? []
        let names = (try? avds.get()).map { AvdParser.names(from: $0.text) } ?? []

        var running: [String: AdbEntry] = [:]
        var phones: [Device] = []
        for entry in entries {
            if entry.isEmulator {
                running[await avdName(of: entry) ?? entry.serial] = entry
            } else {
                phones.append(await phone(entry))
            }
        }
        let allNames = names + running.keys.filter { !names.contains($0) }.sorted()
        var emulators: [Device] = []
        for name in allNames {
            emulators.append(await emulator(name, running: running[name]))
        }
        return .success(phones + emulators)
    }

    private func avdName(of entry: AdbEntry) async -> String? {
        let result = await tools.run(.adb, ["-s", entry.serial, "emu", "avd", "name"], timeout: .seconds(10))
        return (try? result.get()).flatMap { AdbParser.avdName(from: $0.text) }
    }

    private func release(of entry: AdbEntry) async -> String? {
        guard entry.state == "device" else { return nil }
        let result = await tools.run(
            .adb, ["-s", entry.serial, "shell", "getprop", "ro.build.version.release"], timeout: .seconds(10))
        let version = (try? result.get())?.text.trimmed
        return version.flatMap { $0.isEmpty ? nil : "Android \($0)" }
    }

    private func phone(_ entry: AdbEntry) async -> Device {
        Device(
            id: entry.serial, toolID: entry.serial, name: entry.model ?? entry.serial,
            platform: .android, kind: .physical, connection: entry.connection,
            state: entry.deviceState, osVersion: await release(of: entry))
    }

    private func emulator(_ name: String, running: AdbEntry?) async -> Device {
        let info = catalog.info(for: name)
        var version = info.apiLevel.map { "API \($0)" }
        if let running, let release = await release(of: running) { version = release }
        return Device(
            id: "avd:\(name)", toolID: running?.serial,
            name: info.displayName ?? name.replacingOccurrences(of: "_", with: " "),
            platform: .android, kind: .emulator,
            state: running?.deviceState ?? .shutdown, osVersion: version, avdName: name)
    }
}
