import Foundation

/// Everything the user configures. Saved values are authoritative (ADR-0004).
struct AppSettings: Codable, Equatable, Sendable {
    static let logBufferRange = 1...1024
    static let defaultLogBufferMegabytes = 50

    var toolPaths: [ToolKind: String] = [:]
    /// The command that starts each agent, by `AgentKind`, as last used by "Set Up Agents".
    var agentCommands: [String: String] = [:]
    /// The cap of each Log Buffer.
    var logBufferMegabytes = defaultLogBufferMegabytes
    /// Where screenshots and recordings go.
    var captureFolder = defaultCaptureFolder

    /// Where Log Files go, and how long they are kept.
    var logFolder = defaultLogFolder
    var logRetentionDays = defaultLogRetentionDays

    var appearance = AppearancePreference.system

    var logDisplay = LogDisplay()

    /// Looks for a newer release on launch and once a day, and asks before installing it.
    var autoUpdate = true

    /// The floating Cleat: when it shows, and where it sits on each display (by display UUID).
    var quickAccess = QuickAccessVisibility.whileRunning
    /// The mode before Always, which the menu switch goes back to.
    private(set) var quickAccessBeforeAlways = QuickAccessVisibility.whileRunning
    var quickAccessSize = HandleSize.large
    var dockPlacements: [String: DockPlacement] = [:]

    static let defaultLogRetentionDays = 7
    static let logRetentionRange = 1...365
    static var defaultLogFolder: String {
        FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Logs/Cleat").path
    }

    static var defaultCaptureFolder: String {
        FileManager.default.homeDirectoryForCurrentUser.appending(path: "Desktop").path
    }

    init(toolPaths: [ToolKind: String] = [:]) {
        self.toolPaths = toolPaths
    }

    /// Settings saved by an earlier version miss the newer keys.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        toolPaths = try values.decodeIfPresent([ToolKind: String].self, forKey: .toolPaths) ?? [:]
        agentCommands = try values.decodeIfPresent([String: String].self, forKey: .agentCommands) ?? [:]
        logBufferMegabytes = try values.decodeIfPresent(Int.self, forKey: .logBufferMegabytes)
            ?? Self.defaultLogBufferMegabytes
        captureFolder = try values.decodeIfPresent(String.self, forKey: .captureFolder) ?? Self.defaultCaptureFolder
        logFolder = try values.decodeIfPresent(String.self, forKey: .logFolder) ?? Self.defaultLogFolder
        logRetentionDays = try values.decodeIfPresent(Int.self, forKey: .logRetentionDays)
            ?? Self.defaultLogRetentionDays
        appearance = try values.decodeIfPresent(AppearancePreference.self, forKey: .appearance) ?? .system
        logDisplay = try values.decodeIfPresent(LogDisplay.self, forKey: .logDisplay) ?? LogDisplay()
        autoUpdate = try values.decodeIfPresent(Bool.self, forKey: .autoUpdate) ?? true
        quickAccess = try values.decodeIfPresent(QuickAccessVisibility.self, forKey: .quickAccess) ?? .whileRunning
        quickAccessBeforeAlways = try values.decodeIfPresent(
            QuickAccessVisibility.self, forKey: .quickAccessBeforeAlways) ?? .whileRunning
        quickAccessSize = try values.decodeIfPresent(HandleSize.self, forKey: .quickAccessSize) ?? .large
        dockPlacements = try values.decodeIfPresent([String: DockPlacement].self, forKey: .dockPlacements) ?? [:]
    }

    /// Changes when the floating Cleat shows, remembering what the menu switch goes back to.
    mutating func showQuickAccess(_ mode: QuickAccessVisibility) {
        if quickAccess != .always { quickAccessBeforeAlways = quickAccess }
        quickAccess = mode
    }

    func path(_ kind: ToolKind) -> String? {
        guard let path = toolPaths[kind]?.trimmed, !path.isEmpty else { return nil }
        return path
    }
}
