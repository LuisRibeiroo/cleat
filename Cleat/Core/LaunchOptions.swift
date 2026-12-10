import AppKit

/// Debug-only launch arguments used to verify the UI without changing system settings:
/// `--open-window`, `--appearance=light|dark`.
/// Values are joined with `=` because AppKit treats a bare argument as a file to open,
/// which stops the first window from being presented.
struct LaunchOptions: Equatable {
    var opensWindow = false
    var appearance: String?

    private static let appearancePrefix = "--appearance="

    init(arguments: [String]) {
        #if DEBUG
        opensWindow = arguments.contains("--open-window")
        appearance = arguments.lazy
            .compactMap { $0.hasPrefix(Self.appearancePrefix) ? String($0.dropFirst(Self.appearancePrefix.count)) : nil }
            .first
        #endif
    }

    static var current: LaunchOptions {
        LaunchOptions(arguments: ProcessInfo.processInfo.arguments)
    }

    @MainActor
    func applyAppearance() {
        switch appearance {
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        default: break
        }
    }
}
