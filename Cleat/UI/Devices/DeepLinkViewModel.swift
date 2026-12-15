import Observation

@MainActor
@Observable
final class DeepLinkViewModel {
    let project: Project?
    var url = ""
    var selectedID: Device.ID?
    private(set) var open: Command<Void, ToolError>?

    private let services: DeviceToolsViewModel.Services

    init(device: Device?, project: Project?, services: DeviceToolsViewModel.Services) {
        self.project = project
        self.services = services
        selectedID = device?.id
    }

    var devices: [Device] {
        services.devices.byRecentUse(services.devices.devices.filter(\.isReady))
    }

    var history: [String] {
        services.links.urls(for: project?.id)
    }

    /// A URL needs a scheme and no spaces.
    var isValid: Bool {
        url.trimmed.contains(":") && !url.trimmed.contains(where: \.isWhitespace)
    }

    /// Selects from the cached list at once; reconciles once the tools have answered.
    func load() async {
        selectReady()
        await services.devices.refresh()
        selectReady()
    }

    private func selectReady() {
        if !devices.contains(where: { $0.id == selectedID }) { selectedID = devices.first?.id }
    }

    func run() async {
        guard isValid, open?.isRunning != true, let device = devices.first(where: { $0.id == selectedID })
        else { return }
        let apps = AppService(tools: services.tools, runner: services.runner, settings: services.settings)
        let link = url.trimmed
        services.links.add(link, for: project?.id)
        let command = Command<Void, ToolError> { await apps.open(link, on: device) }
        open = command
        await command.execute()
    }
}
