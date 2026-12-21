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
    let deviceActions: DeviceActionsViewModel
    let newSimulator: CreateSimulatorViewModel
    let newEmulator: CreateEmulatorViewModel
    let logs: LogRepository
    let logsModel: LogsViewModel
    let preferences: PreferencesViewModel
    let projects: ProjectRepository
    let projectsModel: ProjectsViewModel
    let navigation = WindowNavigation()
    let runs: RunRepository
    let runsModel: RunsViewModel
    let runComposer: RunComposerViewModel
    let recordings: RecordingRepository
    let deviceLogs: DeviceLogRepository
    let deviceTools: DeviceToolsViewModel
    let lastRun: LastRunRepository
    let menu: MenuViewModel
    let agent: AgentService
    let commandLine: CommandLineViewModel
    let agentSetup: AgentSetupViewModel
    let updates: UpdatesViewModel

    init(dataDirectory: URL) {
        settings = SettingsRepository(directory: dataDirectory)
        shell = ShellEnvironmentService(runner: runner)
        tools = ToolInvoker(settings: settings, runner: runner, shell: shell, alerts: alerts)
        devices = DeviceRepository(
            sources: [SimulatorSource(tools: tools), IPhoneSource(tools: tools),
                      AndroidSource(tools: tools, catalog: AvdCatalog())],
            directory: dataDirectory)
        devicesModel = DevicesViewModel(repository: devices)
        let virtualDevices = VirtualDeviceService(
            tools: tools, runner: runner, logDirectory: dataDirectory.appending(path: "emulator-logs"))
        deviceActions = DeviceActionsViewModel(service: virtualDevices, repository: devices)
        newSimulator = CreateSimulatorViewModel(service: virtualDevices, repository: devices)
        newEmulator = CreateEmulatorViewModel(service: virtualDevices, repository: devices, settings: settings)
        logs = LogRepository(settings: settings)
        preferences = PreferencesViewModel(settings: settings, logs: logs)
        projects = ProjectRepository(directory: dataDirectory)
        logsModel = LogsViewModel(repository: logs, projects: projects)
        projectsModel = ProjectsViewModel(
            repository: projects, flutter: FlutterSDKService(tools: tools),
            detection: OptionDetectionService(tools: tools),
            environment: { [shell] in await shell.environment() })

        let commands = CommandRequestBuilder(
            settings: settings, environment: { [shell] in await shell.environment() })
        runs = RunRepository(
            logs: logs, runner: runner, records: RunRecordStore(directory: dataDirectory),
            drivers: RunDrivers(
                tools: tools, commands: commands, buildDirectory: dataDirectory.appending(path: "build")),
            arguments: RunArgumentsRepository(directory: dataDirectory))
        lastRun = LastRunRepository(directory: dataDirectory)
        runsModel = RunsViewModel(
            repository: runs, devices: devices, memory: RunDeviceRepository(directory: dataDirectory),
            logs: logs, navigation: navigation, lastRun: lastRun)

        runComposer = RunComposerViewModel(
            projects: projectsModel, runs: runsModel, deviceActions: deviceActions, lastRun: lastRun)

        recordings = RecordingRepository(tools: tools, runner: runner)
        deviceLogs = DeviceLogRepository(logs: logs, runner: runner, driver: DeviceLogDriver(tools: tools))
        deviceTools = DeviceToolsViewModel(
            services: .init(
                tools: tools, runner: runner, settings: settings, devices: devices,
                links: DeepLinkRepository(directory: dataDirectory), projects: projects,
                deviceLogs: deviceLogs, navigation: navigation),
            recordings: recordings)

        updates = Self.updates(settings: settings, runs: runs, runner: runner)
        menu = MenuViewModel(sources: .init(
            runs: runs, runsModel: runsModel, devices: devices, deviceActions: deviceActions,
            recordings: recordings, lastRun: lastRun, projects: projectsModel, navigation: navigation,
            updates: updates))

        let skill = SkillInstaller.standard()
        commandLine = CommandLineViewModel(
            installer: .standard(), searchPath: { [shell] in await shell.environment()["PATH"] },
            linkSkill: { [shell] in skill.install(in: skill.configFolder(environment: await shell.environment())) })
        agentSetup = AgentSetupViewModel(services: .init(
            settings: settings,
            launcher: AgentTerminalLauncher(
                scriptFolder: dataDirectory, helpers: Bundle.main.bundleURL.appending(path: "Contents/Helpers")),
            skill: skill, environment: { [shell] in await shell.environment() }))
        agent = AgentService(
            router: AgentCommandRouter(sources: .init(
                projects: projectsModel, projectRepository: projects, devices: devices, runs: runs,
                lastRun: lastRun, settings: settings, runsModel: runsModel, logs: logs,
                deviceActions: deviceActions, navigation: navigation)),
            socketPath: AgentSocketServer.socketPath(in: dataDirectory))

        let detector = Self.detector(runner: runner, shell: shell)
        let checker = ToolCheckService(runner: runner, shellEnvironment: { [shell] in await shell.environment() })
        onboarding = ToolPathsViewModel(mode: .onboarding, repository: settings, detector: detector, checker: checker)
        toolSettings = ToolPathsViewModel(mode: .settings, repository: settings, detector: detector, checker: checker)
    }

    /// On launch and once a day while running (US-034).
    func startLogRetention() {
        Task { [logs] in
            while !Task.isCancelled {
                logs.deleteExpiredFiles()
                try? await Task.sleep(for: .seconds(86_400))
            }
        }
    }

    /// On launch and once a day while running, as long as Auto update is on.
    func startUpdateChecks() {
        Task { [updates] in
            while !Task.isCancelled {
                await updates.autoCheck()
                try? await Task.sleep(for: .seconds(86_400))
            }
        }
    }

    private static func updates(
        settings: SettingsRepository, runs: RunRepository, runner: any ProcessRunning
    ) -> UpdatesViewModel {
        let current = AppVersion(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
            ?? AppVersion("0.0.0")!
        let repository = UpdateRepository(
            releases: ReleaseService(current: current),
            installer: UpdateInstaller(runner: runner, bundleIdentifier: Bundle.main.bundleIdentifier ?? ""),
            source: InstallSourceDetector().detect())
        return UpdatesViewModel(repository: repository, settings: settings, runs: runs)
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
