import AppKit
import UniformTypeIdentifiers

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

    /// Where to save an export, or `nil` when cancelled.
    static func destination(named name: String) -> URL? {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = name
        panel.allowedContentTypes = [.log]
        return panel.runModal() == .OK ? panel.url : nil
    }

    /// An image for a Project's app icon.
    static func pickImage() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.image]
        panel.message = "Choose an image for the app icon."
        return panel.runModal() == .OK ? panel.url : nil
    }

    /// An `.apk`, `.aab`, `.app` or `.ipa`. An `.app` is a folder that is picked whole.
    static func pickBuild() -> String? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.treatsFilePackagesAsDirectories = false
        panel.allowedContentTypes = ["apk", "aab", "ipa", "app"].compactMap { UTType(filenameExtension: $0) }
        return panel.runModal() == .OK ? panel.url?.path : nil
    }
}
