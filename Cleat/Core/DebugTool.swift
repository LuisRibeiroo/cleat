#if DEBUG
/// Opens what only a row's menu reaches, to verify it on screen: `--tool=<action>:<argument>`
/// with `wireless`, `install:<path>`, `launch:<device>`, `link:<device>`, `record:<device>`,
/// `screenshot:<device>`, `applogs:<device>` or `devicelogs:<device>`.
extension AppEnvironment {
    func run(debugTool: String) async {
        let parts = debugTool.split(separator: ":", maxSplits: 1).map(String.init)
        let argument = parts.count > 1 ? parts[1] : ""
        switch parts.first {
        case "wireless": deviceTools.sheet = .wireless
        case "install": deviceTools.openBuild(argument)
        case let action?:
            await devices.refresh()
            let name = argument.replacingOccurrences(of: "_", with: " ")
            guard let device = devices.devices.first(where: {
                $0.isReady && ($0.name == argument || $0.name == name || $0.avdName == argument)
            }) else { return }
            switch action {
            case "launch": deviceTools.sheet = .launch(device)
            case "link": deviceTools.sheet = .deepLink(device, nil)
            case "record": await deviceTools.toggleRecording(device)
            case "screenshot": await deviceTools.screenshot(device)
            case "applogs": deviceTools.sheet = .appLogs(device)
            case "devicelogs": deviceTools.showDeviceLogs(device)
            default: break
            }
        case nil: break
        }
    }
}
#endif
