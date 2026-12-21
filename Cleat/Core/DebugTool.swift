#if DEBUG
import Foundation

/// Opens what only a row's menu reaches, to verify it on screen: `--tool=<action>:<argument>`
/// with `wireless`, `install:<path>`, `launch:<device>`, `link:<device>`, `record:<device>`,
/// `screenshot:<device>`, `applogs:<device>`, `devicelogs:<device>`, `writelogs:<device>`, `files`,
/// `menu:<file>`, `flutter:<device>`, `begin:<folder>`, `beginall:<folder>`, `agentsetup:<folder>`, `leftover:<pid>` or `ready:<file>`.
extension AppEnvironment {
    func run(debugTool: String) async {
        let parts = debugTool.split(separator: ":", maxSplits: 1).map(String.init)
        let argument = parts.count > 1 ? parts[1] : ""
        switch parts.first {
        case "wireless": deviceTools.sheet = .wireless
        case "install": deviceTools.openBuild(argument)
        case "menu": await dumpMenu(to: argument)
        case "begin": await beginConfigurations(ofProjectAt: argument, limit: 1)
        case "beginall": await beginConfigurations(ofProjectAt: argument, limit: .max)
        case "agentsetup":
            projectsModel.add(path: argument)
            navigation.section = .projects
            agentSetup.start(projectName: URL(filePath: argument).lastPathComponent, folder: argument)
        case "leftover": recordLeftover(argument)
        case "ready": writeStartupTime(to: argument)
        case "files":
            navigation.section = .logs
            logsModel.showNewestFile()
        case let action?:
            await devices.refresh()
            let name = argument.replacingOccurrences(of: "_", with: " ")
            guard let device = devices.devices.first(where: {
                $0.isReady && ($0.name == argument || $0.name == name || $0.avdName == argument)
            }) else { return }
            switch action {
            case "launch": deviceTools.sheet = .launch(device)
            case "link": deviceTools.sheet = .deepLink(device, nil)
            case "flutter": await startFlutterRun(on: device)
            case "record": await deviceTools.toggleRecording(device)
            case "screenshot": await deviceTools.screenshot(device)
            case "applogs": deviceTools.sheet = .appLogs(device)
            case "devicelogs": deviceTools.showDeviceLogs(device)
            case "writelogs":
                deviceTools.showDeviceLogs(device)
                if let stream = logs.selected { logsModel.setWriting(true, for: stream) }
            default: break
            }
        case nil: break
        }
    }

    /// `--tool=begin:<folder>`: adds the folder as a Project and starts its first Run Configuration
    /// that needs no Device, to see the app with a Run active. `beginall` starts every one, to see
    /// it with several.
    private func beginConfigurations(ofProjectAt path: String, limit: Int) async {
        projectsModel.add(path: path)
        try? await Task.sleep(for: .seconds(2))
        guard let project = projectsModel.projects.last else { return }
        await projectsModel.load(project.id)
        for configuration in projectsModel.configurations(for: project.id).filter({ !$0.needsDevice }).prefix(limit) {
            runsModel.begin(configuration, of: project, on: nil)
        }
    }
}
#endif
