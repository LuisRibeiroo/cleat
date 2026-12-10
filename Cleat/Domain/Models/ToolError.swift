import Foundation

/// Why a call to an external tool failed.
enum ToolError: LocalizedError, Equatable, Sendable {
    /// No Tool Path is set.
    case notConfigured(ToolKind)
    /// The saved Tool Path no longer exists.
    case missing(ToolKind, path: String)
    case failed(message: String, exitCode: Int32)
    case launch(String)
    case timedOut(String)
    case unreadableOutput(String)

    var errorDescription: String? {
        switch self {
        case let .notConfigured(kind): "\(kind.title) is not set. Open Settings to choose it."
        case let .missing(kind, path): "\(kind.title) is no longer at \(path)."
        case let .failed(message, exitCode): message.isEmpty ? "The tool exited with code \(exitCode)." : message
        case let .launch(reason): reason
        case let .timedOut(tool): "\(tool) did not answer in time."
        case let .unreadableOutput(tool): "Could not read the output of \(tool)."
        }
    }

    init(_ error: ProcessError) {
        switch error {
        case let .launchFailed(executable, reason): self = .launch("\(executable): \(reason)")
        case let .timedOut(executable): self = .timedOut((executable as NSString).lastPathComponent)
        case .cancelled: self = .launch("Cancelled.")
        }
    }
}
