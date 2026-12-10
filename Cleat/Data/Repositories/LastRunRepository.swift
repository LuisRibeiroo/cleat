import Foundation

/// The Run Configuration started last, for "Run again" (US-035).
@MainActor
final class LastRunRepository {
    struct LastRun: Codable, Equatable, Sendable {
        var projectID: Project.ID
        var configurationID: RunConfiguration.ID
        var title: String
        var deviceID: Device.ID?
        var deviceName: String?
    }

    private(set) var last: LastRun?
    private let store: JSONStore<LastRun>

    init(directory: URL) {
        store = JSONStore(directory: directory, name: "last-run")
        last = try? store.load()
    }

    func remember(_ run: LastRun) {
        last = run
        // Losing it only loses a shortcut.
        try? store.save(run)
    }
}
