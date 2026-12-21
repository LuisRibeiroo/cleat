import AppKit

/// Opens a terminal running an agent in a folder, with a `.command` script, which needs no
/// permission to control the terminal app.
struct AgentTerminalLauncher {
    let scriptFolder: URL
    /// Holds `cleat`, so the agent finds it even when it is not linked on the PATH.
    let helpers: URL
    var open: @MainActor (URL) -> Bool = { NSWorkspace.shared.open($0) }

    /// An interactive login shell, so the PATH and the aliases are the user's own.
    func script(command: String, arguments: [String], folder: String) -> String {
        let program = command.hasPrefix("/") ? command.shellQuoted : command
        return """
            #!/bin/zsh -il
            cd -- \(folder.shellQuoted) || exit 1
            export PATH="$PATH:"\(helpers.path(percentEncoded: false).shellQuoted)
            \(([program] + arguments.map(\.shellQuoted)).joined(separator: " "))

            """
    }

    @MainActor
    func launch(command: String, arguments: [String], folder: String) -> Result<Void, ToolError> {
        let file = scriptFolder.appending(path: "agent-setup.command")
        do {
            try FileManager.default.createDirectory(at: scriptFolder, withIntermediateDirectories: true)
            try script(command: command, arguments: arguments, folder: folder)
                .write(to: file, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path(percentEncoded: false))
        } catch {
            return .failure(ToolError.launch("Could not prepare the terminal: \(error.localizedDescription)"))
        }
        return open(file) ? .success(()) : .failure(ToolError.launch("No app could open the terminal script."))
    }
}
