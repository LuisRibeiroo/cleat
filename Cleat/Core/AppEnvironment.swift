import Foundation

/// Composition root: every dependency is created and wired here.
@MainActor
final class AppEnvironment {
    let settings: SettingsRepository
    let alerts = ToolAlerts()
    let runner: any ProcessRunning = ProcessRunner()
    let shell: ShellEnvironmentService
    let tools: ToolInvoker
    let onboarding: ToolPathsViewModel
    let toolSettings: ToolPathsViewModel
    let devices: DeviceRepository
    let devicesModel: DevicesViewModel

    init(dataDirectory: URL) {
        settings = SettingsRepository(directory: dataDirectory)
        shell = ShellEnvironmentService(runner: runner)
        tools = ToolInvoker(settings: settings, runner: runner, shell: shell, alerts: alerts)
        devices = DeviceRepository(
            sources: [SimulatorSource(tools: tools), IPhoneSource(tools: tools),
                      AndroidSource(tools: tools, catalog: AvdCatalog())],
            directory: dataDirectory)
        devicesModel = DevicesViewModel(repository: devices)

        let detector = Self.detector(runner: runner, shell: shell)
        let checker = ToolCheckService(runner: runner, shellEnvironment: { [shell] in await shell.environment() })
        onboarding = ToolPathsViewModel(mode: .onboarding, repository: settings, detector: detector, checker: checker)
        toolSettings = ToolPathsViewModel(mode: .settings, repository: settings, detector: detector, checker: checker)
    }

    private static func detector(runner: any ProcessRunning, shell: ShellEnvironmentService) -> ToolDetectionService {
        ToolDetectionService(
            appEnvironment: ProcessInfo.processInfo.environment,
            shellEnvironment: { await shell.environment() },
            commandOutput: { executable, arguments in
                let request = ProcessRequest(executable: executable, arguments: arguments)
                guard let output = try? await runner.run(request, timeout: .seconds(15)),
                      output.isSuccess else { return nil }
                return output.text.trimmed
            })
    }
}
