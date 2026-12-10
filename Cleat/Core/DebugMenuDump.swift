#if DEBUG
import AppKit

/// `--tool=menu:<file>` writes the menu bar item's menu while a Run and a recording are on,
/// since nothing outside the app can open that menu without taking over the screen.
extension AppEnvironment {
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
        var lines = ["icon: \(menu.icon.rawValue)"]
        for window in NSApp.windows where window.className == "NSStatusBarWindow" {
            guard let item = window.value(forKey: "statusItem") as? NSStatusItem, let content = item.menu
            else { continue }
            content.delegate?.menuNeedsUpdate?(content)
            content.update()
            // As when the user opens it.
            NotificationCenter.default.post(name: NSMenu.didBeginTrackingNotification, object: content)
            try? await Task.sleep(for: .milliseconds(200))
            lines.append("refreshes on open: \(devices.isRefreshing)")
            Self.describe(content, indent: "", into: &lines)
        }
        try? lines.joined(separator: "\n").write(toFile: path, atomically: true, encoding: .utf8)
        await runs.stopAll()
        await recordings.stopAll()
    }

    private static func describe(_ menu: NSMenu, indent: String, into lines: inout [String]) {
        for item in menu.items {
            let title = item.isSeparatorItem ? "---" : item.title
            lines.append(indent + title + (item.isEnabled ? "" : " (disabled)"))
            if let submenu = item.submenu {
                submenu.delegate?.menuNeedsUpdate?(submenu)
                describe(submenu, indent: indent + "    ", into: &lines)
            }
        }
    }
}
#endif
