#if DEBUG
import AppKit

/// Reads the menu bar item's menu from inside the app, since nothing outside it can open
/// that menu without taking over the screen.
extension AppEnvironment {
    /// `--tool=menu:<file>`: the menu while a command Run and a recording are on.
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

    /// The icon, the items, whether opening refreshes Devices and what "Open Cleat" does.
    func writeMenu(to path: String) async {
        var lines = ["icon: \(menu.icon.rawValue)", "window before: \(Self.hasWindow)"]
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
            let open = content.indexOfItem(withTitle: "Open Cleat")
            if open >= 0 { content.performActionForItem(at: open) }
            try? await Task.sleep(for: .seconds(1))
            lines.append("window after Open Cleat: \(Self.hasWindow)")
        }
        try? lines.joined(separator: "\n").write(toFile: path, atomically: true, encoding: .utf8)
    }

    private static var hasWindow: Bool {
        NSApp.windows.contains { $0.styleMask.contains(.titled) && $0.isVisible }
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
