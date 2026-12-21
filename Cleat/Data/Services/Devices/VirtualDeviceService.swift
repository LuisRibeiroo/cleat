import Foundation

/// Boots, shuts down, wipes, creates and deletes Simulators and Emulators.
@MainActor
struct VirtualDeviceService {
    private static let alreadyBooted = "current state: Booted"
    private static let alreadyShutdown = "current state: Shutdown"
    private static let logTailLines = 5

    let tools: any ToolInvoking
    let runner: any ProcessRunning
    /// Where detached Emulators write their output.
    let logDirectory: URL
    var pollInterval: Duration = .seconds(2)
    var bootTimeout: Duration = .seconds(120)
    var isAlive: @Sendable (pid_t) -> Bool = { kill($0, 0) == 0 }
    var fileSystem = FileSystem.real
    var emulatorWindow = EmulatorWindow()

    func perform(_ action: DeviceAction, on device: Device) async -> Result<Void, ToolError> {
        switch device.kind {
        case .simulator: await simulator(action, device)
        case .emulator: await emulator(action, device)
        case .physical: .failure(.launch("Physical Devices cannot be booted or wiped."))
        }
    }

    /// Brings the window of a Virtual Device that is up to the front.
    func show(_ device: Device) async -> Result<Void, ToolError> {
        guard device.kind != .physical, let id = device.toolID else {
            return .failure(.launch("This Device has no window to show."))
        }
        return device.kind == .simulator ? await showSimulator(id) : emulatorWindow.show(serial: id)
    }

    // MARK: Simulators

    private func simulator(_ action: DeviceAction, _ device: Device) async -> Result<Void, ToolError> {
        guard let udid = device.toolID else { return .failure(.launch("The Simulator has no UDID.")) }
        switch action {
        case .boot, .coldBoot:
            return await simctl(["boot", udid], tolerating: Self.alreadyBooted).asyncFlatMap {
                await showSimulator(udid)
            }
        case .shutDown:
            return await simctl(["shutdown", udid], tolerating: Self.alreadyShutdown)
        case .wipe:
            return await simctl(["shutdown", udid], tolerating: Self.alreadyShutdown).asyncFlatMap {
                await simctl(["erase", udid])
            }
        case .delete:
            return await simctl(["delete", udid])
        }
    }

    private func simctl(_ arguments: [String], tolerating marker: String? = nil) async -> Result<Void, ToolError> {
        switch await tools.run(.xcrun, ["simctl"] + arguments) {
        case .success: .success(())
        case let .failure(.failed(message, _)) where marker.map(message.contains) == true: .success(())
        case let .failure(error): .failure(error)
        }
    }

    /// `simctl boot` is headless. The window comes from Simulator.app, which Xcode 27
    /// replaced with DeviceHub.app.
    private func showSimulator(_ udid: String) async -> Result<Void, ToolError> {
        await tools.request(.xcrun, [], in: nil).asyncFlatMap { request in
            guard let arguments = openArguments(udid, developer: request.environment["DEVELOPER_DIR"] ?? "") else {
                return .failure(.launch("No app to show the Simulator was found in Xcode."))
            }
            do throws(ProcessError) {
                let output = try await runner.run(
                    ProcessRequest(executable: "/usr/bin/open", arguments: arguments), timeout: .seconds(30))
                return output.isSuccess
                    ? .success(()) : .failure(.failed(message: output.diagnostic, exitCode: output.exitCode))
            } catch {
                return .failure(ToolError(error))
            }
        }
    }

    private func openArguments(_ udid: String, developer: String) -> [String]? {
        let simulator = "\(developer)/Applications/Simulator.app"
        if fileSystem.isDirectory(simulator) {
            return ["-a", simulator, "--args", "-CurrentDeviceUDID", udid]
        }
        let hub = (developer as NSString).deletingLastPathComponent + "/Applications/DeviceHub.app"
        return fileSystem.isDirectory(hub) ? ["-a", hub] : nil
    }

    func createSimulator(name: String, deviceType: String, runtime: String) async -> Result<Void, ToolError> {
        await simctl(["create", name, deviceType, runtime])
    }

    func runtimes() async -> Result<[SimulatorRuntime], ToolError> {
        await tools.run(.xcrun, ["simctl", "list", "-j", "runtimes"]).flatMap { output in
            Result { () throws(ToolError) in try SimctlParser.runtimes(from: output.standardOutput) }
        }
    }

    // MARK: Emulators

    private func emulator(_ action: DeviceAction, _ device: Device) async -> Result<Void, ToolError> {
        guard let name = device.avdName else { return .failure(.launch("The Emulator has no AVD name.")) }
        switch action {
        case .boot:
            return await start(name, options: [])
        case .coldBoot:
            return await start(name, options: ["-no-snapshot-load"])
        case .shutDown:
            return await shutDown(device)
        case .wipe:
            return await shutDownIfRunning(device).asyncFlatMap { await start(name, options: ["-wipe-data"]) }
        case .delete:
            return await shutDownIfRunning(device).asyncFlatMap { await avdmanager(["delete", "avd", "-n", name]) }
        }
    }

    /// Starts the Emulator detached, so it outlives Cleat (ADR-0006), and waits for `adb`.
    private func start(_ name: String, options: [String]) async -> Result<Void, ToolError> {
        let log = logDirectory.appending(path: "emulator-\(name).log")
        return await tools.request(.emulator, ["-avd", name] + options, in: nil).asyncFlatMap { request in
            do throws(ProcessError) {
                try? FileManager.default.createDirectory(at: logDirectory, withIntermediateDirectories: true)
                let pid = try runner.spawnDetached(request, logFile: log.path)
                return await waitForBoot(name, pid: pid, log: log)
            } catch {
                return .failure(ToolError(error))
            }
        }
    }

    private func waitForBoot(_ name: String, pid: pid_t, log: URL) async -> Result<Void, ToolError> {
        let deadline = ContinuousClock.now + bootTimeout
        while ContinuousClock.now < deadline {
            if await serial(ofAVD: name) != nil { return .success(()) }
            guard isAlive(pid) else {
                return .failure(.failed(message: tail(of: log), exitCode: 1))
            }
            guard (try? await Task.sleep(for: pollInterval)) != nil else { break }
        }
        return .failure(.timedOut("The Emulator"))
    }

    private func tail(of log: URL) -> String {
        let text = (try? String(contentsOf: log, encoding: .utf8)) ?? ""
        return text.trimmed.lines.suffix(Self.logTailLines).joined(separator: "\n")
    }

    private func serial(ofAVD name: String) async -> String? {
        guard let output = try? await tools.run(.adb, ["devices", "-l"]).get() else { return nil }
        for entry in AdbParser.devices(from: output.text) where entry.isEmulator && entry.state == "device" {
            let answer = await tools.run(.adb, ["-s", entry.serial, "emu", "avd", "name"], timeout: .seconds(10))
            if (try? answer.get()).flatMap({ AdbParser.avdName(from: $0.text) }) == name { return entry.serial }
        }
        return nil
    }

    private func shutDownIfRunning(_ device: Device) async -> Result<Void, ToolError> {
        device.toolID == nil ? .success(()) : await shutDown(device)
    }

    private func shutDown(_ device: Device) async -> Result<Void, ToolError> {
        guard let serial = device.toolID else { return .success(()) }
        return await tools.run(.adb, ["-s", serial, "emu", "kill"]).asyncFlatMap { _ in
            await waitUntilGone(serial)
        }
    }

    private func waitUntilGone(_ serial: String) async -> Result<Void, ToolError> {
        let deadline = ContinuousClock.now + bootTimeout
        while ContinuousClock.now < deadline {
            guard let output = try? await tools.run(.adb, ["devices", "-l"]).get(),
                  AdbParser.devices(from: output.text).contains(where: { $0.serial == serial })
            else { return .success(()) }
            guard (try? await Task.sleep(for: pollInterval)) != nil else { break }
        }
        return .failure(.timedOut("The Emulator"))
    }

    private func avdmanager(_ arguments: [String]) async -> Result<Void, ToolError> {
        await tools.run(.avdmanager, arguments, timeout: .seconds(120)).map { _ in }
    }

    func createEmulator(name: String, profile: String, image: SystemImage) async -> Result<Void, ToolError> {
        await avdmanager(["create", "avd", "-n", name, "-k", image.id, "-d", profile])
    }

    func deviceProfiles() async -> Result<[String], ToolError> {
        await tools.run(.avdmanager, ["list", "device", "-c"]).map { output in
            // Gradle-style notices contain spaces; profile ids do not always, so drop log lines only.
            output.text.lines.map(\.trimmed).filter { !$0.isEmpty && !$0.hasPrefix("[") && !$0.contains("Warning") }
        }
    }
}
