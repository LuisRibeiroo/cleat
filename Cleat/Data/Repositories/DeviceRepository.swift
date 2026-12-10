import Foundation
import Observation

/// Source of truth for the Device list. Refreshes only on request (FR-5).
@MainActor
@Observable
final class DeviceRepository {
    private(set) var devices: [Device]
    private(set) var isRefreshing = false
    /// Why a tool's Devices are missing from the list, by source title.
    private(set) var failures: [String: ToolError] = [:]

    private let sources: [any DeviceSource]
    private let cache: JSONStore<[Device]>
    private var refreshTask: Task<Void, Never>?

    init(sources: [any DeviceSource], directory: URL) {
        self.sources = sources
        cache = JSONStore(directory: directory, name: "devices")
        devices = (try? cache.load()) ?? []
    }

    /// Queries every source. Callers during a refresh wait for the one in flight.
    func refresh() async {
        if let refreshTask { return await refreshTask.value }
        let task = Task { await performRefresh() }
        refreshTask = task
        await task.value
        refreshTask = nil
    }

    func device(id: Device.ID) -> Device? {
        devices.first { $0.id == id }
    }

    private func performRefresh() async {
        isRefreshing = true
        let running = sources.map { source in
            (source.title, Task { await source.devices() })
        }
        var found: [Device] = []
        var failed: [String: ToolError] = [:]
        for (title, task) in running {
            switch await task.value {
            case let .success(devices): found += devices
            case let .failure(error): failed[title] = error
            }
        }
        devices = found
        failures = failed
        isRefreshing = false
        // The cache only speeds up the next open; failing to write it is not an error.
        try? cache.save(found)
    }
}
