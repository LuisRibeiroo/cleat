import Foundation

extension AgentCommandRouter {
    /// The screens `cleat open` knows. `onboarding` is the window: it shows the first-run setup
    /// when the Tool Paths have not been confirmed yet.
    static let screens = ["devices", "projects", "logs", "settings", "onboarding"]

    /// Brings a screen forward for the user. Only the window and Settings can be opened this way.
    func open(_ args: AgentArguments) -> AgentResult {
        guard let screen = args.string("screen")?.lowercased(), Self.screens.contains(screen) else {
            let list = Self.screens.joined(separator: ", ")
            return .error(.usage("Say which screen to open: \(list).", next: "cleat open devices"))
        }
        switch screen {
        case "settings":
            // The one thing a handoff sends the user to Settings for.
            sources.navigation.settingsCategory = .toolPaths
            windows.openSettings()
        case "onboarding":
            windows.openWindow()
        default:
            if let section = SidebarSection(rawValue: screen) { sources.navigation.section = section }
            windows.openWindow()
        }
        return .data(["opened": .string(screen)])
    }
}
