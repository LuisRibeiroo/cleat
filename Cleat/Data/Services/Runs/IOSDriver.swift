import Foundation

/// Builds a scheme, installs the app and launches it with its console attached (US-026).
struct IOSDriver: RunDriver {
    struct Target {
        var root: String
        var container: String
        var scheme: String
        var configuration: String
    }

    let target: Target
    let tools: any ToolInvoking
    let buildDirectory: URL

    func drive(_ run: Run) async throws(RunFailure) {
        guard let udid = run.device?.toolID, let isSimulator = run.device.map({ $0.kind == .simulator })
        else { throw RunFailure(message: "An iOS Run needs a Device.") }
        let derived = buildDirectory.appending(path: "derived/\(run.project.id.uuidString)")
        try await build(run, udid: udid, derived: derived)
        let sdk = isSimulator ? "iphonesimulator" : "iphoneos"
        let app = try Self.app(
            in: derived.appending(path: "Build/Products/\(target.configuration)-\(sdk)"), scheme: target.scheme)
        let bundleID = try Self.bundleID(of: app)
        let install = isSimulator
            ? ["simctl", "install", udid, app.path]
            : ["devicectl", "device", "install", "app", "--device", udid, app.path]
        run.stream.note("$ xcrun \(install.joined(separator: " "))")
        try await run.session.run(await tools.runRequest(.xcrun, install, in: nil))
        let launch = isSimulator
            ? ["simctl", "launch", "--console-pty", "--terminate-running-process", udid, bundleID]
            : ["devicectl", "device", "process", "launch", "--console", "--terminate-existing",
               "--device", udid, bundleID]
        run.stream.note("$ xcrun \(launch.joined(separator: " "))")
        let request = try await tools.runRequest(.xcrun, launch, in: nil)
        let process = try run.session.spawn(request)
        run.markRunning()
        let code = await run.session.follow(process)
        guard code == 0 else { throw RunSession.exited(request, code: code) }
    }

    private func build(_ run: Run, udid: String, derived: URL) async throws(RunFailure) {
        let container = target.container.hasSuffix(".xcworkspace") ? "-workspace" : "-project"
        let arguments = [
            container, target.container, "-scheme", target.scheme, "-configuration", target.configuration,
            "-destination", "id=\(udid)", "-derivedDataPath", derived.path, "build",
        ] + (try run.extraWords())
        run.stream.note("$ xcodebuild \(arguments.joined(separator: " "))")
        try await run.session.run(await tools.runRequest(.xcodebuild, arguments, in: target.root))
    }

    /// The scheme's app, else the only one that is not a test runner.
    static func app(in products: URL, scheme: String) throws(RunFailure) -> URL {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: products.path)) ?? []
        let apps = names.filter { $0.hasSuffix(".app") && !$0.hasSuffix("-Runner.app") }.sorted()
        guard let name = apps.first(where: { $0 == "\(scheme).app" }) ?? apps.first else {
            throw RunFailure(message: "The build produced no app in \(products.path).")
        }
        return products.appending(path: name)
    }

    static func bundleID(of app: URL) throws(RunFailure) -> String {
        let plist = app.appending(path: "Info.plist")
        guard let data = try? Data(contentsOf: plist),
              let object = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let identifier = object["CFBundleIdentifier"] as? String
        else { throw RunFailure(message: "Could not read the bundle ID in \(plist.path).") }
        return identifier
    }
}
