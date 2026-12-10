import Foundation
@testable import Cleat

/// The real tools of this Mac, with settings saved in a throwaway folder.
@MainActor
struct IntegrationTools {
    let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let runner = ProcessRunner()
    let settings: SettingsRepository
    let tools: ToolInvoker

    static var isEnabled: Bool { ProcessInfo.processInfo.environment["CLEAT_INTEGRATION"] == "1" }

    init() async {
        let runner = runner
        let shell = ShellEnvironmentService(runner: runner)
        let detector = ToolDetectionService(
            appEnvironment: ProcessInfo.processInfo.environment,
            shellEnvironment: { await shell.environment() },
            commandOutput: { path, arguments in
                let output = try? await runner.run(
                    ProcessRequest(executable: path, arguments: arguments), timeout: .seconds(15))
                return output?.isSuccess == true ? output?.text.trimmed : nil
            })
        settings = SettingsRepository(directory: directory)
        let found = await detector.detect()
        _ = settings.save(AppSettings(toolPaths: found.mapValues(\.path)))
        tools = ToolInvoker(settings: settings, runner: runner, shell: shell, alerts: ToolAlerts())
    }

    func devices() -> DeviceRepository {
        DeviceRepository(
            sources: [SimulatorSource(tools: tools), AndroidSource(tools: tools, catalog: AvdCatalog())],
            directory: directory)
    }
}
