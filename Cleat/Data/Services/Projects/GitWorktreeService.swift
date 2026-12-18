import Foundation

/// Asks git which worktrees a folder's repository has. It is how the editor finds them too: they
/// sit inside the Project, in an editor's folder (`~/.cursor/worktrees`) or anywhere else.
///
/// `/usr/bin/git` is part of macOS and is not a Tool Path (ADR-0004): nothing to choose between.
struct GitWorktreeService: Sendable {
    static let gitPath = "/usr/bin/git"
    /// Git exits with this when the folder is not in a repository.
    static let notARepository: Int32 = 128

    private let runner: any ProcessRunning
    private let executable: String

    init(runner: any ProcessRunning = ProcessRunner(), executable: String = Self.gitPath) {
        self.runner = runner
        self.executable = executable
    }

    /// Every worktree of the repository holding `folder`, the main one first. A folder outside a
    /// repository has none. They are not yet narrowed to what can run (see `Worktree.runnable`).
    func worktrees(containing folder: String) async -> Result<[Worktree], ToolError> {
        var environment = ProcessInfo.processInfo.environment
        // Looking must never take a lock a running git needs, nor ask a question.
        environment["GIT_OPTIONAL_LOCKS"] = "0"
        environment["GIT_TERMINAL_PROMPT"] = "0"
        environment["LC_ALL"] = "C"
        let request = ProcessRequest(
            executable: executable, arguments: ["-C", folder, "worktree", "list", "--porcelain"],
            environment: environment)
        do {
            let output = try await runner.run(request, timeout: .seconds(10))
            if output.exitCode == Self.notARepository { return .success([]) }
            guard output.isSuccess else { return .failure(.failed(message: output.diagnostic, exitCode: output.exitCode)) }
            return .success(Worktree.parse(output.text))
        } catch {
            return .failure(ToolError(error))
        }
    }
}
