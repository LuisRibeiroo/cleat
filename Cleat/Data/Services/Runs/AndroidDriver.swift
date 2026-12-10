import Foundation

/// Installs a variant, launches it and follows its logcat (US-027).
struct AndroidDriver: RunDriver {
    let module: String
    let variant: String
    let tools: any ToolInvoking
    var pollInterval: Duration = .seconds(1)

    func drive(_ run: Run) async throws(RunFailure) {
        guard let serial = run.device?.toolID else { throw RunFailure(message: "An Android Run needs a Device.") }
        let root = run.project.path
        try await install(run, serial: serial, root: root)
        let folder = "\(root)/\(module.replacingOccurrences(of: ":", with: "/"))/build/outputs/apk"
        let package = try Self.applicationID(in: folder, variant: variant)
        try await launch(package, on: serial, run: run)
        run.markRunning()
        try await followApp(package, on: serial, run: run)
    }

    private func install(_ run: Run, serial: String, root: String) async throws(RunFailure) {
        let task = ":\(module):install\(variant.prefix(1).uppercased())\(variant.dropFirst())"
        var request = try await tools.runRequest(.gradle(root: root), [task, "--console=plain"], in: root)
        request.environment["ANDROID_SERIAL"] = serial
        run.stream.note("$ ./gradlew \(task)")
        try await run.session.run(request)
    }

    /// From the metadata the Android Gradle plugin writes beside each APK.
    static func applicationID(in outputs: String, variant: String) throws(RunFailure) -> String {
        let files = FileManager.default.enumerator(atPath: outputs)?.compactMap { $0 as? String } ?? []
        for file in files where file.hasSuffix("output-metadata.json") {
            let metadata = JSONC.dictionary(atPath: "\(outputs)/\(file)")
            if metadata?["variantName"] as? String == variant, let id = metadata?["applicationId"] as? String {
                return id
            }
        }
        throw RunFailure(message: "Could not find the application ID of \(variant) under \(outputs).")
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

    /// `logcat --pid` follows one process, so a restarted app needs a new one.
    private func followApp(_ package: String, on serial: String, run: Run) async throws(RunFailure) {
        var attached: Logcat?
        while !run.session.isStopping {
            let running = await tools.run(.adb, ["-s", serial, "shell", "pidof", package])
            let pid = (try? running.get())?.text.split(whereSeparator: \.isWhitespace).first.map(String.init)
            if let pid, pid != attached?.appPID {
                await attached?.stop()
                let arguments = ["-s", serial, "logcat", "-v", "threadtime", "--pid=\(pid)"]
                let process = try run.session.spawn(await tools.runRequest(.adb, arguments, in: nil))
                run.stream.note("Attached to \(package), process \(pid).")
                attached = Logcat(appPID: pid, process: process, session: run.session)
            }
            if let code = attached?.exitCode, !run.session.isStopping {
                throw RunFailure(message: "adb logcat ended. Is the Device still connected?", exitCode: code)
            }
            try? await Task.sleep(for: pollInterval)
        }
        await attached?.stop()
    }
}

/// One `adb logcat` attached to one app process.
@MainActor
private final class Logcat {
    let appPID: String
    private(set) var exitCode: Int32?
    private let process: any RunningProcess
    private var task: Task<Void, Never>?

    init(appPID: String, process: any RunningProcess, session: RunSession) {
        self.appPID = appPID
        self.process = process
        task = Task { exitCode = await session.follow(process) }
    }

    func stop() async {
        await process.stop(grace: .seconds(1))
        await task?.value
    }
}
