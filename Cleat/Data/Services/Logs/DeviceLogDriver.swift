import Foundation

/// Starts the Log Source of a Device and returns when it ends.
@MainActor
struct DeviceLogDriver {
    let tools: any ToolInvoking
    var pollInterval: Duration = .seconds(1)

    static func format(for source: DeviceLogSource, on device: Device) -> LogFormat {
        if case .flutter = source { return .plain }
        return switch (device.platform, device.kind) {
        case (.android, _): .logcat
        case (.ios, .physical): .plain
        case (.ios, _): .ndjson
        }
    }

    func drive(_ source: DeviceLogSource, on device: Device, session: RunSession) async throws(RunFailure) {
        guard let id = device.toolID else { throw RunFailure(message: "\(device.name) is not running.") }
        switch (source, device.platform, device.kind) {
        case let (.flutter(project), _, _):
            let tool = EditorConfig(root: project.path).flutterTool
            try await follow(tool, ["logs", "-d", id], in: project.path, session: session)
        case (.wholeDevice, .android, _):
            try await follow(.adb, ["-s", id, "logcat", "-v", "threadtime"], session: session)
        case let (.app(package, _), .android, _):
            let follower = LogcatFollower(tools: tools, session: session, pollInterval: pollInterval)
            try await follower.follow(package, on: id)
        case let (.app(bundleID, _), .ios, .physical):
            let arguments = ["devicectl", "device", "process", "launch", "--console", "--terminate-existing",
                             "--device", id, bundleID]
            try await follow(.xcrun, arguments, session: session)
        case let (.app(bundleID, _), .ios, _):
            let executable = try await executableName(of: bundleID, on: id)
            let predicate = "process == \"\(executable)\""
            let arguments = Self.simulatorStream(id) + ["--level", "debug", "--predicate", predicate]
            try await follow(.xcrun, arguments, session: session)
        case (.wholeDevice, .ios, .physical):
            throw RunFailure(message: "A Physical iPhone does not give its whole log.")
        case (.wholeDevice, .ios, _):
            try await follow(.xcrun, Self.simulatorStream(id), session: session)
        }
    }

    private static func simulatorStream(_ udid: String) -> [String] {
        ["simctl", "spawn", udid, "log", "stream", "--style", "ndjson"]
    }

    /// The process name `log` knows the app by.
    private func executableName(of bundleID: String, on udid: String) async throws(RunFailure) -> String {
        let app = try await tools.runOutput(.xcrun, ["simctl", "get_app_container", udid, bundleID, "app"]).trimmed
        let info = FileManager.default.contents(atPath: "\(app)/Info.plist").flatMap {
            (try? PropertyListSerialization.propertyList(from: $0, format: nil)) as? [String: Any]
        }
        guard let name = info?["CFBundleExecutable"] as? String else {
            throw RunFailure(message: "Could not read the executable name of \(bundleID).")
        }
        return name
    }

    private func follow(_ tool: Tool, _ arguments: [String], in directory: String? = nil, session: RunSession)
        async throws(RunFailure) {
        let request = try await tools.runRequest(tool, arguments, in: directory)
        let name = tool == .xcrun || tool == .adb ? (request.executable as NSString).lastPathComponent : "flutter"
        session.stream.note("$ \(name) \(arguments.joined(separator: " "))")
        let process = try session.spawn(request)
        let code = await session.follow(process)
        guard code == 0 || session.isStopping else { throw RunSession.exited(request, code: code) }
    }
}
