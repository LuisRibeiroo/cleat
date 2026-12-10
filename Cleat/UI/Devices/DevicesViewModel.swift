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

    var isRefreshing: Bool { repository.isRefreshing }
    var isEmpty: Bool { repository.devices.isEmpty }
    var groups: [DeviceGroup] { Self.group(repository.devices) }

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
}
