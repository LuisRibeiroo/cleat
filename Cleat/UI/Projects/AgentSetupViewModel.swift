import Foundation
import Observation

/// "Set Up Agents…": opens the user's agent in a Project's folder to run `cleat init`. It writes
/// nothing in the Project itself; the agent asks and edits.
@MainActor
@Observable
final class AgentSetupViewModel {
    struct Request: Identifiable, Equatable {
        var projectName: String
        var folder: String
        var id: String { folder }
    }

    struct Services {
        let settings: SettingsRepository
        let launcher: AgentTerminalLauncher
        let skill: SkillInstaller
        let environment: () async -> [String: String]
        var fileSystem = FileSystem.real
    }

    /// The sheet, while there is one.
    var request: Request?
    private(set) var kind = AgentKind.claude
    var command = ""
    private(set) var copied = false
    /// Agents found on the login shell's `PATH`.
    private(set) var detected: [AgentKind: String] = [:]
    private(set) var isDetecting = false

    @ObservationIgnored private let services: Services
    @ObservationIgnored private(set) lazy var open = Command<Void, ToolError> { [unowned self] in await launch() }

    init(services: Services) {
        self.services = services
    }

    var canOpen: Bool { AgentKind.isValid(command: command.trimmed) && !open.isRunning }

    func start(projectName: String, folder: String) {
        open.reset()
        copied = false
        request = Request(projectName: projectName, folder: folder)
    }

    /// Picks the agent used before, else the first one found.
    func load() async {
        isDetecting = true
        detected = find(in: await services.environment()["PATH"] ?? "")
        isDetecting = false
        let saved = services.settings.settings.agentCommands
        select(AgentKind.allCases.first { saved[$0.rawValue] != nil || detected[$0] != nil } ?? .claude)
    }

    /// The saved command wins over a detected one (ADR-0004).
    func select(_ kind: AgentKind) {
        self.kind = kind
        command = services.settings.settings.agentCommands[kind.rawValue] ?? detected[kind] ?? ""
    }

    func copyPrompt() {
        ClipboardService.copy(AgentKind.prompt)
        copied = true
    }

    private func find(in searchPath: String) -> [AgentKind: String] {
        var found: [AgentKind: String] = [:]
        for kind in AgentKind.allCases {
            found[kind] = searchPath.split(separator: ":").map { "\($0)/\(kind.executable)" }
                .first { services.fileSystem.exists($0, asFolder: false) }
        }
        return found
    }

    private func launch() async -> Result<Void, ToolError> {
        let command = command.trimmed
        guard let request, AgentKind.isValid(command: command) else {
            return .failure(ToolError.launch("Enter the path of the agent, or the name of its command."))
        }
        if command.hasPrefix("/"), !services.fileSystem.exists(command, asFolder: false) {
            return .failure(ToolError.launch("There is no program at \(command)."))
        }
        remember(command)
        let hasSkill = await installSkill(for: command)
        return services.launcher.launch(command: command, arguments: kind.arguments(hasSkill: hasSkill), folder: request.folder)
    }

    /// An alias may point Claude Code at another folder, so its skill cannot be counted on.
    private func installSkill(for command: String) async -> Bool {
        guard kind == .claude else { return false }
        let folder = services.skill.configFolder(environment: await services.environment())
        let installed = services.skill.install(in: folder)
        return installed && (command.hasPrefix("/") || command == kind.executable)
    }

    private func remember(_ command: String) {
        var settings = services.settings.settings
        settings.agentCommands[kind.rawValue] = command
        // Not being able to remember it does not stop the setup.
        _ = services.settings.save(settings)
    }
}
