import Foundation
import Observation

struct DeviceGroup: Identifiable, Equatable {
    var platform: Device.Platform
    var kind: Device.Kind
    var devices: [Device]

    var id: String { "\(platform.rawValue)-\(kind.rawValue)" }
    var title: String { "\(platform.title) · \(kind.pluralTitle)" }
}

@MainActor
@Observable
final class DevicesViewModel {
    private let repository: DeviceRepository

    init(repository: DeviceRepository) {
        self.repository = repository
    }

    /// Which platform the one list shows.
    enum Filter: String, CaseIterable, Identifiable {
        case all, ios, android

        var id: String { rawValue }

        func includes(_ device: Device) -> Bool {
            switch self {
            case .all: true
            case .ios: device.platform == .ios
            case .android: device.platform == .android
            }
        }
    }

    var filter = Filter.all
    var searchText = ""

    var isRefreshing: Bool { repository.isRefreshing }
    var isEmpty: Bool { repository.devices.isEmpty }
    var groups: [DeviceGroup] { Self.group(repository.devices) }
    /// Every Device of every platform and kind in one list, filtered and ordered.
    var rows: [Device] {
        Self.rows(repository.devices, filter: filter, search: searchText, lastUsed: repository.lastUsed)
    }

    func count(_ filter: Filter) -> Int {
        repository.devices.filter(filter.includes).count
    }

    var failures: [String] {
        repository.failures.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value.localizedDescription)" }
    }

    func refresh() async {
        await repository.refresh()
    }

    /// By platform, then kind, keeping each tool's own order. Empty groups are left out.
    static func group(_ devices: [Device]) -> [DeviceGroup] {
        Device.Platform.allCases.flatMap { platform in
            Device.Kind.allCases.compactMap { kind in
                let members = devices.filter { $0.platform == platform && $0.kind == kind }
                return members.isEmpty ? nil : DeviceGroup(platform: platform, kind: kind, devices: members)
            }
        }
    }

    /// The Device used for a Run most recently first, so the ones used most stay on top. Among
    /// the rest: ready Devices, then the ones changing state, then the others; by name within each.
    /// Physical Devices and Virtual Devices of both platforms share the list.
    static func rows(
        _ devices: [Device], filter: Filter, search: String, lastUsed: [Device.ID: Date] = [:]
    ) -> [Device] {
        let query = search.trimmingCharacters(in: .whitespaces)
        let shown = devices
            .filter(filter.includes)
            .filter { query.isEmpty || $0.name.localizedStandardContains(query) }
        return DeviceOrdering.byRecentUse(shown, lastUsed: lastUsed) { lhs, rhs in
            let (left, right) = (rank(lhs), rank(rhs))
            return left == right ? lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending : left < right
        }
    }

    private static func rank(_ device: Device) -> Int {
        switch device.state {
        case .booted, .connected: 0
        case .booting, .shuttingDown, .unauthorized: 1
        case .shutdown, .offline, .unavailable: 2
        }
    }
}
