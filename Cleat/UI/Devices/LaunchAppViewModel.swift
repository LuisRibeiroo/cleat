import Observation

@MainActor
@Observable
final class LaunchAppViewModel {
    let device: Device
    var filter = ""
    var selectedID: InstalledApp.ID?
    private(set) var apps: Command<[InstalledApp], ToolError>
    private(set) var launch: Command<Void, ToolError>?

    private let service: AppService

    init(device: Device, service: AppService) {
        self.device = device
        self.service = service
        apps = Command { await service.apps(on: device) }
    }

    var shown: [InstalledApp] {
        let all = apps.value ?? []
        guard !filter.trimmed.isEmpty else { return all }
        return all.filter {
            $0.name.localizedCaseInsensitiveContains(filter.trimmed)
                || $0.id.localizedCaseInsensitiveContains(filter.trimmed)
        }
    }

    func load() async {
        await apps.execute()
    }

    func run() async {
        guard let selectedID, launch?.isRunning != true else { return }
        let command = Command<Void, ToolError> { [service, device] in await service.launch(selectedID, on: device) }
        launch = command
        await command.execute()
    }
}
