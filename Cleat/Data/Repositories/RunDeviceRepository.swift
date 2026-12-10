import Foundation

/// The Device last chosen for each Run Configuration (US-023).
@MainActor
final class RunDeviceRepository {
    private let store: JSONStore<[String: String]>
    private var choices: [String: String]

    init(directory: URL) {
        store = JSONStore(directory: directory, name: "run-devices")
        choices = (try? store.load()) ?? [:]
    }

    func deviceID(for configuration: RunConfiguration, of project: Project) -> Device.ID? {
        choices[key(configuration, project)]
    }

    func remember(_ device: Device.ID, for configuration: RunConfiguration, of project: Project) {
        choices[key(configuration, project)] = device
        // Forgetting a choice only means picking it again.
        try? store.save(choices)
    }

    private func key(_ configuration: RunConfiguration, _ project: Project) -> String {
        "\(project.id)|\(configuration.id)"
    }
}
