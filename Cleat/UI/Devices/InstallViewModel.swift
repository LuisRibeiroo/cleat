import Observation

@MainActor
@Observable
final class InstallViewModel {
    let artifact: BuildArtifact
    var selectedID: Device.ID?
    private(set) var appID: String?
    private(set) var install: Command<Void, ToolError>?
    private(set) var launch: Command<Void, ToolError>?

    private let services: DeviceToolsViewModel.Services

    init(artifact: BuildArtifact, services: DeviceToolsViewModel.Services) {
        self.artifact = artifact
        self.services = services
    }

    var devices: [Device] {
        services.devices.byRecentUse(services.devices.devices.filter(artifact.supports))
    }

    var isLoadingDevices: Bool { services.devices.isRefreshing }

    private var selected: Device? {
        devices.first { $0.id == selectedID }
    }

    /// Why an `.aab` cannot be installed on this Mac as configured.
    var unavailableReason: String? {
        guard artifact.kind == .aab else { return nil }
        let settings = services.settings.settings
        if settings.path(.bundletool) == nil { return "Installing an .aab needs bundletool. Set it in Settings." }
        if settings.path(.jdk) == nil { return "Installing an .aab needs a JDK. Set it in Settings." }
        return nil
    }

    var canInstall: Bool {
        selected != nil && unavailableReason == nil && install?.isRunning != true
    }

    /// Selects from the cached list at once; reconciles once the tools have answered.
    func load() async {
        selectCompatible()
        await services.devices.refresh()
        selectCompatible()
    }

    private func selectCompatible() {
        if !devices.contains(where: { $0.id == selectedID }) { selectedID = devices.first?.id }
    }

    func run() async {
        guard canInstall, let device = selected else { return }
        let apps = AppService(tools: services.tools, runner: services.runner, settings: services.settings)
        let command = Command<Void, ToolError> { [artifact] in await apps.install(artifact, on: device) }
        install = command
        launch = nil
        await command.execute()
        guard command.error == nil else { return }
        let reader = ArtifactReader(tools: services.tools, runner: services.runner, settings: services.settings)
        appID = await reader.appID(of: artifact)
    }

    func launchInstalled() async {
        guard let appID, let device = selected else { return }
        let apps = AppService(tools: services.tools, runner: services.runner, settings: services.settings)
        let command = Command<Void, ToolError> { await apps.launch(appID, on: device) }
        launch = command
        await command.execute()
    }
}
