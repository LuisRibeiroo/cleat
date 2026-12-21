import Darwin
import Foundation

/// Who is calling: a person at a terminal, or an LLM agent running a shell. `cleat init` writes
/// files only for the first.
enum Caller {
    /// Set by the agents in the shells they run.
    private static let agentVariables = [
        "CLAUDECODE", "AI_AGENT", "AGENT", "GEMINI_CLI", "CURSOR_AGENT", "CODEX_THREAD_ID", "CODEX_SANDBOX",
        "CODEX_CI", "OPENCODE_CLIENT", "CLINE_ACTIVE", "AUGMENT_AGENT",
    ]

    /// Without a terminal nobody can answer a question, so it counts as an agent too.
    static var isAgent: Bool {
        let environment = ProcessInfo.processInfo.environment
        return agentVariables.contains { !(environment[$0] ?? "").isEmpty } || isatty(STDIN_FILENO) == 0 || isatty(STDOUT_FILENO) == 0
    }
}
