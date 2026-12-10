import Foundation

/// A `CommandStep` as a process: the login shell's environment, the Tool Paths, then the
/// step's own variables.
@MainActor
struct CommandRequestBuilder {
    let settings: SettingsRepository
    let environment: @Sendable () async -> [String: String]

    func request(for step: CommandStep) async throws(RunFailure) -> ProcessRequest {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: step.workingDirectory, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            throw RunFailure(message: "The folder \(step.workingDirectory) does not exist.")
        }
        var variables = ToolInvoker.environment(await environment(), settings: settings.settings)
        // Python holds its output back when it is not writing to a terminal.
        variables["PYTHONUNBUFFERED"] = "1"
        variables.merge(step.environment) { _, new in new }
        let (executable, arguments) = switch step.line {
        case let .shell(command): (variables["SHELL"] ?? "/bin/zsh", ["-c", command])
        case let .process(executable, arguments): ("/usr/bin/env", [executable] + arguments)
        }
        return ProcessRequest(
            executable: executable, arguments: arguments,
            environment: variables, workingDirectory: step.workingDirectory)
    }
}
