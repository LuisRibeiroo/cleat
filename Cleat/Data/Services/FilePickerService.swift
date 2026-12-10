import AppKit

@MainActor
enum FilePickerService {
    /// Asks for a file or a folder. Packages can be entered, because the JDK lives inside
    /// `Android Studio.app`.
    static func pick(folder: Bool, startingAt path: String) -> String? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = folder
        panel.canChooseFiles = !folder
        panel.allowsMultipleSelection = false
        panel.showsHiddenFiles = true
        panel.treatsFilePackagesAsDirectories = true
        panel.resolvesAliases = false
        if !path.isEmpty {
            panel.directoryURL = URL(filePath: path).deletingLastPathComponent()
        }
        return panel.runModal() == .OK ? panel.url?.path : nil
    }
}
