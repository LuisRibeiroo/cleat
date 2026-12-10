#if DEBUG
import Foundation

/// States the UI only reaches through a real Run or a crash, plus the startup measurement.
extension AppEnvironment {
    /// `--tool=flutter:<device>`: a Flutter Run on the Device, its menu written next to the
    /// data, then the Device chooser for a second Run of the same configuration.
    func startFlutterRun(on device: Device) async {
        guard let project = projects.projects.first(where: { $0.stacks.contains(.flutter) }) else { return }
        await projectsModel.load(project.id)
        let configurations = projectsModel.configurations(for: project.id)
        guard let flutter = configurations.first(where: {
            if case .flutter = $0.kind { true } else { false }
        }) else { return }
        runsModel.begin(flutter, of: project, on: device)
        while runs.active.contains(where: { !$0.canReload }) {
            try? await Task.sleep(for: .seconds(1))
        }
        await writeMenu(to: LaunchOptions.current.dataDirectory.appending(path: "menu-flutter.txt").path)
        navigation.section = .projects
        projectsModel.selectedID = project.id
        await runsModel.startAnother(flutter, of: project)
        runsModel.selectedDeviceID = device.id
    }

    /// `--tool=leftover:<pid>`: records a process as a Run's, as a crash would leave it.
    func recordLeftover(_ pid: String) {
        guard let pid = pid_t(pid) else { return }
        RunRecordStore(directory: LaunchOptions.current.dataDirectory).add(pid, name: "leftover check")
    }

    /// `--tool=ready:<file>`: seconds from process start until the app could act.
    func writeStartupTime(to path: String) {
        guard let started = RunRecordStore.startTime(of: getpid()) else { return }
        let seconds = Date.now.timeIntervalSince1970 - Double(started) / 1_000_000
        try? "\(seconds)".write(toFile: path, atomically: true, encoding: .utf8)
    }
}
#endif
