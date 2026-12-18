import Foundation
import Observation

/// The Run Configurations started last, for "Run again" (US-035) and the Project screen.
@MainActor
@Observable
final class LastRunRepository {
    struct LastRun: Codable, Equatable, Sendable {
        var projectID: Project.ID
        var configurationID: RunConfiguration.ID
        var title: String
        var deviceID: Device.ID?
        var deviceName: String?
        /// The folder of the worktree it ran from, when it was not the one the user added.
        var checkout: String?

        /// The same Run Configuration of the same Project, from the same worktree.
        func isSameRecipe(as other: LastRun) -> Bool {
            projectID == other.projectID && configurationID == other.configurationID && checkout == other.checkout
        }
    }

    private static let limit = 20

    private(set) var last: LastRun?
    /// Newest first, one per Run Configuration.
    private(set) var recent: [LastRun]
    @ObservationIgnored private let store: JSONStore<LastRun>
    @ObservationIgnored private let recentStore: JSONStore<[LastRun]>

    init(directory: URL) {
        store = JSONStore(directory: directory, name: "last-run")
        recentStore = JSONStore(directory: directory, name: "recent-runs")
        let saved = try? store.load()
        last = saved
        recent = (try? recentStore.load()) ?? saved.map { [$0] } ?? []
    }

    func remember(_ run: LastRun) {
        last = run
        let others = recent.filter { !$0.isSameRecipe(as: run) }
        recent = Array(([run] + others).prefix(Self.limit))
        // Losing them only loses shortcuts.
        try? store.save(run)
        try? recentStore.save(recent)
    }
}
