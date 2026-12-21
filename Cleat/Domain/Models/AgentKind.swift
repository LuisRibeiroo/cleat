import Foundation

/// An LLM agent's command line that "Set Up Agents" can open in a terminal.
enum AgentKind: String, CaseIterable, Identifiable, Sendable {
    case claude, gemini

    /// What an agent is asked when it has no `cleat` skill to run.
    static let prompt = "Run `cleat init` and follow its instructions."
    static let skillPrompt = "/cleat init"

    var id: String { rawValue }
    var executable: String { rawValue }

    func arguments(hasSkill: Bool) -> [String] {
        switch self {
        case .claude: [hasSkill ? Self.skillPrompt : Self.prompt]
        case .gemini: ["-i", Self.prompt]
        }
    }

    /// A path to a program, or the name of a command or alias: nothing a shell would read further.
    static func isValid(command: String) -> Bool {
        if command.hasPrefix("/") { return !command.contains("\n") }
        return !command.isEmpty && command.allSatisfy { $0.isLetter || $0.isNumber || "._-".contains($0) }
    }
}
