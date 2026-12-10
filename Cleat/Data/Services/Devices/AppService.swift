import Foundation

/// Installs, lists and launches apps, and opens URLs (US-012 to US-015).
@MainActor
struct AppService {
    let tools: any ToolInvoking
    let runner: any ProcessRunning
    let settings: SettingsRepository

    func install(_ artifact: BuildArtifact, on device: Device) async -> Result<Void, ToolError> {
        guard let id = device.toolID, artifact.supports(device) else {
            return .failure(.launch("\(device.name) cannot install \(artifact.name)."))
        }
        return switch artifact.kind {
        case .apk:
            await checked(.adb, ["-s", id, "install", "-r", artifact.path], failure: "Failure")
        case .aab:
            await installBundle(artifact.path, serial: id)
        case .simulatorApp:
            await checked(.xcrun, ["simctl", "install", id, artifact.path])
        case .ipa, .deviceApp:
            await checked(.xcrun, ["devicectl", "device", "install", "app", "--device", id, artifact.path])
        }
    }

    private func installBundle(_ path: String, serial: String) async -> Result<Void, ToolError> {
        guard let adb = settings.settings.path(.adb) else { return .failure(.notConfigured(.adb)) }
        let folder = FileManager.default.temporaryDirectory.appending(path: "cleat-aab-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let apks = folder.appending(path: "app.apks").path
        let device = ["--device-id=\(serial)", "--adb=\(adb)"]
        return await checked(
            .bundletool, ["build-apks", "--bundle=\(path)", "--output=\(apks)", "--connected-device"] + device
        ).asyncFlatMap {
            await checked(.bundletool, ["install-apks", "--apks=\(apks)"] + device)
        }
    }

    /// `failure` is text that means failure even when the tool exits 0.
    private func checked(_ tool: Tool, _ arguments: [String], failure: String? = nil)
        async -> Result<Void, ToolError> {
        await tools.run(tool, arguments, timeout: .seconds(600)).flatMap { output in
            let text = output.diagnostic
            guard let failure, text.contains(failure) else { return .success(()) }
            return .failure(.failed(message: text, exitCode: output.exitCode))
        }
    }

    func launch(_ appID: String, on device: Device) async -> Result<Void, ToolError> {
        guard let id = device.toolID else { return .failure(.launch("\(device.name) is not running.")) }
        return switch (device.platform, device.kind) {
        case (.android, _):
            // Without `--pct-syskeys 0`, monkey aborts on a Device with no physical keys.
            await checked(
                .adb,
                ["-s", id, "shell", "monkey", "--pct-syskeys", "0", "-p", appID,
                 "-c", "android.intent.category.LAUNCHER", "1"],
                failure: "No activities found")
        case (.ios, .physical):
            await checked(.xcrun, ["devicectl", "device", "process", "launch", "--device", id, appID])
        case (.ios, _):
            await checked(.xcrun, ["simctl", "launch", id, appID])
        }
    }

    func open(_ url: String, on device: Device) async -> Result<Void, ToolError> {
        guard let id = device.toolID else { return .failure(.launch("\(device.name) is not running.")) }
        return switch (device.platform, device.kind) {
        case (.android, _):
            await checked(
                .adb,
                ["-s", id, "shell", "am", "start", "-a", "android.intent.action.VIEW", "-d", url.shellQuoted],
                failure: "Error:")
        case (.ios, .physical):
            await checked(.xcrun, ["devicectl", "device", "process", "openURL", "--device", id, url])
        case (.ios, _):
            await checked(.xcrun, ["simctl", "openurl", id, url])
        }
    }
}
