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
        let others = recent.filter { $0.projectID != run.projectID || $0.configurationID != run.configurationID }
        recent = Array(([run] + others).prefix(Self.limit))
        // Losing them only loses shortcuts.
        try? store.save(run)
        try? recentStore.save(recent)
    }
}
