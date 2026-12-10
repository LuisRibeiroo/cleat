import Foundation

extension AppService {
    /// The apps the user installed, by name.
    func apps(on device: Device) async -> Result<[InstalledApp], ToolError> {
        guard let id = device.toolID else { return .failure(.launch("\(device.name) is not running.")) }
        let found: Result<[InstalledApp], ToolError> = switch (device.platform, device.kind) {
        case (.android, _):
            await tools.run(.adb, ["-s", id, "shell", "pm", "list", "packages", "-3"])
                .map { Self.parsePackages($0.text) }
        case (.ios, .physical): await phoneApps(id)
        case (.ios, _):
            await tools.run(.xcrun, ["simctl", "listapps", id]).flatMap { output in
                Result { () throws(ToolError) in try Self.parseSimulatorApps(output.standardOutput) }
            }
        }
        return found.map { apps in
            apps.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }

    static func parsePackages(_ text: String) -> [InstalledApp] {
        text.lines.compactMap { line in
            let line = line.trimmed
            guard line.hasPrefix("package:") else { return nil }
            let package = String(line.dropFirst("package:".count))
            return InstalledApp(id: package, name: package)
        }
    }

    /// `simctl listapps` prints an old-style property list.
    static func parseSimulatorApps(_ data: Data) throws(ToolError) -> [InstalledApp] {
        guard let apps = (try? PropertyListSerialization.propertyList(from: data, format: nil))
                as? [String: [String: Any]] else { throw .unreadableOutput("simctl listapps") }
        return apps.compactMap { id, info in
            guard info["ApplicationType"] as? String == "User" else { return nil }
            let name = info["CFBundleDisplayName"] as? String ?? info["CFBundleName"] as? String
            return InstalledApp(id: id, name: name ?? id)
        }
    }

    private func phoneApps(_ id: String) async -> Result<[InstalledApp], ToolError> {
        let file = FileManager.default.temporaryDirectory.appending(path: "cleat-apps-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let arguments = ["devicectl", "device", "info", "apps", "--device", id, "--json-output", file.path]
        return await tools.run(.xcrun, arguments, timeout: .seconds(60)).flatMap { _ in
            Result { () throws(ToolError) in try Self.parsePhoneApps((try? Data(contentsOf: file)) ?? Data()) }
        }
    }

    static func parsePhoneApps(_ data: Data) throws(ToolError) -> [InstalledApp] {
        guard let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let apps = (object["result"] as? [String: Any])?["apps"] as? [[String: Any]]
        else { throw .unreadableOutput("devicectl") }
        return apps.compactMap { app in
            guard let id = app["bundleIdentifier"] as? String else { return nil }
            return InstalledApp(id: id, name: app["name"] as? String ?? id)
        }
    }
}
