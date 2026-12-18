import Foundation

/// Installs a variant, launches it and follows its logcat (US-027).
struct AndroidDriver: RunDriver {
    let module: String
    let variant: String
    let tools: any ToolInvoking
    var pollInterval: Duration = .seconds(1)

    func drive(_ run: Run) async throws(RunFailure) {
        guard let serial = run.device?.toolID else { throw RunFailure(message: "An Android Run needs a Device.") }
        let root = run.project.root
        try await install(run, serial: serial, root: root)
        let folder = "\(root)/\(module.replacingOccurrences(of: ":", with: "/"))/build/outputs/apk"
        let package = try Self.applicationID(in: folder, variant: variant)
        try await launch(package, on: serial, run: run)
        run.markRunning()
        let follower = LogcatFollower(tools: tools, session: run.session, pollInterval: pollInterval)
        try await follower.follow(package, on: serial)
    }

    private func install(_ run: Run, serial: String, root: String) async throws(RunFailure) {
        let task = ":\(module):install\(variant.prefix(1).uppercased())\(variant.dropFirst())"
        let extra = try run.extraWords()
        var request = try await tools.runRequest(.gradle(root: root), [task, "--console=plain"] + extra, in: root)
        request.environment["ANDROID_SERIAL"] = serial
        run.stream.note("$ ./gradlew \(([task] + extra).joined(separator: " "))")
        try await run.session.run(request)
    }

    /// From the metadata the Android Gradle plugin writes beside each APK.
    static func applicationID(in outputs: String, variant: String) throws(RunFailure) -> String {
        for metadata in Self.metadata(in: outputs) where metadata["variantName"] as? String == variant {
            if let id = metadata["applicationId"] as? String { return id }
        }
        throw RunFailure(message: "Could not find the application ID of \(variant) under \(outputs).")
    }

    /// Of every variant built so far.
    static func applicationIDs(in outputs: String) -> [String] {
        metadata(in: outputs).compactMap { $0["applicationId"] as? String }
    }

    private static func metadata(in outputs: String) -> [[String: Any]] {
        let files = FileManager.default.enumerator(atPath: outputs)?.compactMap { $0 as? String } ?? []
        return files.filter { $0.hasSuffix("output-metadata.json") }
            .compactMap { JSONC.dictionary(atPath: "\(outputs)/\($0)") }
    }

    private func launch(_ package: String, on serial: String, run: Run) async throws(RunFailure) {
        let resolved = try await tools.runOutput(.adb, [
            "-s", serial, "shell", "cmd", "package", "resolve-activity", "--brief",
            "-c", "android.intent.category.LAUNCHER", package,
        ])
        guard let activity = resolved.lines.map(\.trimmed).last(where: { $0.hasPrefix("\(package)/") }) else {
            throw RunFailure(message: "\(package) has no launcher activity.")
        }
        run.stream.note("$ adb shell am start -n \(activity)")
        let started = try await tools.runOutput(.adb, ["-s", serial, "shell", "am", "start", "-n", activity])
        // `am start` exits 0 even when it fails.
        guard !started.contains("Error") else { throw RunFailure(message: started.trimmed) }
    }
}
