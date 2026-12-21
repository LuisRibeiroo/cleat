import AppKit

/// The window of a running Emulator. Each one writes a `pid_<pid>.ini` file about itself,
/// which is how its `adb` serial leads to its process.
@MainActor
struct EmulatorWindow {
    var directory = URL.cachesDirectory.appending(path: "TemporaryItems/avd/running")
    var activate: @MainActor (pid_t) -> Bool = EmulatorWindow.bringToFront

    func show(serial: String) -> Result<Void, ToolError> {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        // A file may outlive its Emulator, so every one with this serial is tried.
        for file in files {
            guard let pid = Self.pid(fromFileName: file.lastPathComponent),
                  let text = try? String(contentsOf: file, encoding: .utf8)
            else { continue }
            let values = AvdParser.ini(from: text)
            guard values["port.serial"].map({ "emulator-\($0)" }) == serial else { continue }
            if Self.isWindowless(values) {
                return .failure(.launch("This Emulator has no window of its own, as when it runs inside Android Studio."))
            }
            if activate(pid) { return .success(()) }
        }
        return .failure(.launch("The Emulator window could not be brought to the front."))
    }

    nonisolated static func pid(fromFileName name: String) -> pid_t? {
        guard name.hasPrefix("pid_"), name.hasSuffix(".ini") else { return nil }
        return pid_t(name.dropFirst("pid_".count).dropLast(".ini".count))
    }

    nonisolated static func isWindowless(_ values: [String: String]) -> Bool {
        let commandLine = values["cmdline"] ?? ""
        return ["-no-window", "-qt-hide-window"].contains { commandLine.contains($0) }
    }

    /// macOS lets an app come forward only when the active one hands it over.
    private static func bringToFront(_ pid: pid_t) -> Bool {
        guard let app = NSRunningApplication(processIdentifier: pid) else { return false }
        NSApp.activate()
        NSApp.yieldActivation(to: app)
        return app.activate(from: .current, options: .activateAllWindows)
    }
}
