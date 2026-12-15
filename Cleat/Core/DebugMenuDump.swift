#if DEBUG
import AppKit

/// Reads the menu bar popover's state from inside the app, since nothing outside it can open
/// it without taking over the screen.
extension AppEnvironment {
    /// `--tool=menu:<file>`: the popover while a command Run and a recording are on.
    func dumpMenu(to path: String) async {
        await devices.refresh()
        let simulator = devices.devices.first { $0.isReady && $0.name.hasPrefix("cleat-tmp") }
        if let simulator { await deviceTools.toggleRecording(simulator) }
        if let project = projects.projects.first {
            await projectsModel.load(project.id)
            let command = projectsModel.configurations(for: project.id).first { !$0.needsDevice }
            if let command { runsModel.begin(command, of: project, on: nil) }
        }
        try? await Task.sleep(for: .seconds(3))
        await writeMenu(to: path)
        await runs.stopAll()
        await recordings.stopAll()
    }

    /// The icon, what the popover shows and whether opening it refreshes Devices.
    func writeMenu(to path: String) async {
        var lines = ["icon: \(menu.icon)", "summary: \(menu.summary)"]
        let refresh = Task { await menu.opened() }
        try? await Task.sleep(for: .milliseconds(200))
        lines.append("refreshes on open: \(devices.isRefreshing)")
        await refresh.value
        lines += menu.activeRuns.map { "run: \($0.title) · \($0.state.title)" }
        lines += menu.failedRuns.map { "failed run: \($0.title)" }
        lines += menu.recordings.map { "recording: \($0.device.name)" }
        lines += menu.runningDevices.map { "running device: \($0.name)" }
        lines += menu.bootableDevices.map { "bootable device: \($0.name)" }
        try? lines.joined(separator: "\n").write(toFile: path, atomically: true, encoding: .utf8)
    }
}
#endif
