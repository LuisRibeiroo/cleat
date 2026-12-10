enum RunState: Equatable, Sendable {
    case starting
    case running
    /// `exitCode` is `nil` when the user stopped it.
    case stopped(exitCode: Int32?)
    case failed(message: String, exitCode: Int32?)

    var isActive: Bool { self == .starting || self == .running }
}

/// Why a Run could not go on.
struct RunFailure: Error, Equatable, Sendable {
    var message: String
    var exitCode: Int32?

    static let stopped = RunFailure(message: "Stopped.")
}
