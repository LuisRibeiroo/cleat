import Foundation

/// Follows one app's logcat. `logcat --pid` follows one process, so a restarted app needs a
/// new one (US-027, US-031).
@MainActor
struct LogcatFollower {
    let tools: any ToolInvoking
    let session: RunSession
    var pollInterval: Duration = .seconds(1)

    /// Returns when the session stops.
    func follow(_ package: String, on serial: String) async throws(RunFailure) {
        var attached: Logcat?
        var isWaiting = false
        while !session.isStopping {
            let running = await tools.run(.adb, ["-s", serial, "shell", "pidof", package])
            let pid = (try? running.get())?.text.split(whereSeparator: \.isWhitespace).first.map(String.init)
            if let pid, pid != attached?.appPID {
                await attached?.stop()
                let arguments = ["-s", serial, "logcat", "-v", "threadtime", "--pid=\(pid)"]
                let process = try session.spawn(await tools.runRequest(.adb, arguments, in: nil))
                session.stream.note("Attached to \(package), process \(pid).")
                attached = Logcat(appPID: pid, process: process, session: session)
            } else if attached == nil, !isWaiting {
                session.stream.note("Waiting for \(package) to start…")
                isWaiting = true
            }
            if let code = attached?.exitCode, !session.isStopping {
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
