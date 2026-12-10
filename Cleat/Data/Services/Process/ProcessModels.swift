import Foundation

/// Everything needed to start a child process. `environment` is the child's full environment.
struct ProcessRequest: Equatable, Sendable {
    var executable: String
    var arguments: [String] = []
    var environment: [String: String] = ProcessInfo.processInfo.environment
    var workingDirectory: String?
}

struct ProcessOutput: Equatable, Sendable {
    var exitCode: Int32
    var standardOutput = Data()
    var standardError = Data()

    var isSuccess: Bool { exitCode == 0 }
    var text: String { String(decoding: standardOutput, as: UTF8.self) }
    var errorText: String { String(decoding: standardError, as: UTF8.self) }

    /// What to show when the tool failed: stderr, or stdout when stderr is empty.
    var diagnostic: String {
        errorText.trimmed.isEmpty ? text.trimmed : errorText.trimmed
    }
}

enum ProcessError: Error, Equatable, Sendable {
    case launchFailed(executable: String, reason: String)
    case timedOut(executable: String)
    case cancelled
}

enum OutputChannel: Sendable {
    case standardOutput
    case standardError
}

struct OutputChunk: Sendable {
    var channel: OutputChannel
    var data: Data
}
