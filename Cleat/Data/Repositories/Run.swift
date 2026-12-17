import Foundation
import Observation

/// One start of a Run Configuration, from start until stop (see CONTEXT.md).
@MainActor
@Observable
final class Run: Identifiable {
    nonisolated let id = UUID()
    let project: Project
    let configuration: RunConfiguration
    let device: Device?
    /// As they were when this Run started.
    let extraArguments: String
    let startedAt = Date.now
    private(set) var endedAt: Date?
    private(set) var state = RunState.starting
    /// Set once a Flutter app accepts hot reload and hot restart.
    private(set) var canReload = false
    private(set) var isReloading = false
    /// Outcome of the last reload or restart.
    private(set) var reloadMessage: String?
    /// The last reload or restart came back with an error.
    private(set) var reloadFailed = false
    /// The user looked at, or dismissed, its failure.
    private(set) var isSeen = false

    var isUnseenFailure: Bool {
        guard case .failed = state else { return false }
        return !isSeen
    }

    @ObservationIgnored let session: RunSession
    @ObservationIgnored var task: Task<Void, Never>?
    @ObservationIgnored var isStopRequested = false
    @ObservationIgnored private var daemon: FlutterDaemon?

    init(
        project: Project, configuration: RunConfiguration, device: Device?, session: RunSession,
        extraArguments: String = ""
    ) {
        self.extraArguments = extraArguments
        self.project = project
        self.configuration = configuration
        self.device = device
        self.session = session
    }

    var stream: LogStream { session.stream }
    var title: String { "\(project.name) · \(configuration.name)" }

    /// The Extra Arguments one by one, for a process that no shell reads them for.
    func extraWords() throws(RunFailure) -> [String] {
        guard let words = extraArguments.shellWords else {
            throw RunFailure(message: "The Extra Arguments have an unclosed quote: \(extraArguments)")
        }
        return words
    }

    func markRunning() {
        guard state == .starting else { return }
        state = .running
    }

    /// The Flutter app is up.
    func accept(_ daemon: FlutterDaemon) {
        self.daemon = daemon
        canReload = true
        markRunning()
    }

    func reload(fullRestart: Bool) async {
        guard canReload, !isReloading, let daemon else { return }
        isReloading = true
        reloadMessage = nil
        let start = ContinuousClock.now
        let error = await daemon.restart(fullRestart: fullRestart)
        let seconds = (ContinuousClock.now - start) / .seconds(1)
        let verb = fullRestart ? "Restarted" : "Reloaded"
        reloadFailed = error != nil
        reloadMessage = error ?? "\(verb) in \(seconds.formatted(.number.precision(.fractionLength(1)))) s"
        isReloading = false
    }

    func markSeen() {
        isSeen = true
    }

    func finish(_ final: RunState) {
        state = final
        canReload = false
        daemon = nil
        endedAt = .now
        stream.markStopped()
    }
}
