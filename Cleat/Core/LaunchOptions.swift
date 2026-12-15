import AppKit

/// Debug-only launch arguments used to verify the UI without touching real settings:
/// `--open-window`, `--preview-popover`, `--preview-settings`, `--appearance=light|dark`, `--data-dir=<folder>`, `--sheet=<name>`,
/// `--section=<name>`, `--log-flood`,
/// `--add-project=<folder>`, `--tool=<action>` (see `DebugTool`).
/// Values are joined with `=` because AppKit treats a bare argument as a file to open,
/// which stops the first window from being presented.
struct LaunchOptions: Equatable {
    var opensWindow = false
    var previewsPopover = false
    var previewsSettings = false
    var appearance: String?
    var dataDirectoryOverride: String?
    var sheet: String?
    var section: String?
    var floodsLogs = false
    var projectToAdd: String?
    var tool: String?
    var isRunningTests = false

    init(arguments: [String], environment: [String: String] = [:]) {
        isRunningTests = environment["XCTestConfigurationFilePath"] != nil
        #if DEBUG
        opensWindow = arguments.contains("--open-window")
        previewsPopover = arguments.contains("--preview-popover")
        previewsSettings = arguments.contains("--preview-settings")
        appearance = Self.value(of: "--appearance=", in: arguments)
        dataDirectoryOverride = Self.value(of: "--data-dir=", in: arguments)
        sheet = Self.value(of: "--sheet=", in: arguments)
        section = Self.value(of: "--section=", in: arguments)
        floodsLogs = arguments.contains("--log-flood")
        projectToAdd = Self.value(of: "--add-project=", in: arguments)
        tool = Self.value(of: "--tool=", in: arguments)
        #endif
    }

    static var current: LaunchOptions {
        LaunchOptions(arguments: ProcessInfo.processInfo.arguments,
                      environment: ProcessInfo.processInfo.environment)
    }

    /// Application Support, or a throwaway folder while testing.
    var dataDirectory: URL {
        if let dataDirectoryOverride { return URL(filePath: dataDirectoryOverride) }
        if isRunningTests { return FileManager.default.temporaryDirectory.appending(path: "CleatTestHost") }
        return URL.applicationSupportDirectory.appending(path: "Cleat")
    }

    @MainActor
    func applyAppearance() {
        switch appearance {
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        default: break
        }
    }

    private static func value(of prefix: String, in arguments: [String]) -> String? {
        arguments.lazy
            .filter { $0.hasPrefix(prefix) }
            .map { String($0.dropFirst(prefix.count)) }
            .first
    }
}
