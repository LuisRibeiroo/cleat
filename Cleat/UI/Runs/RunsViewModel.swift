import Foundation
import Observation

@MainActor
@Observable
final class RunsViewModel {
    /// A Run Configuration waiting for the user to pick a Device.
    struct Choice: Identifiable {
        let project: Project
        let configuration: RunConfiguration

        var id: String { "\(project.id)|\(configuration.id)" }
    }

    var choice: Choice?
    var selectedDeviceID: Device.ID?

    private let repository: RunRepository
    private let devices: DeviceRepository
    private let memory: RunDeviceRepository
    private let logs: LogRepository
    private let navigation: WindowNavigation
    private let lastRun: LastRunRepository

    init(repository: RunRepository, devices: DeviceRepository, memory: RunDeviceRepository,
         logs: LogRepository, navigation: WindowNavigation, lastRun: LastRunRepository) {
        self.lastRun = lastRun
        self.repository = repository
        self.devices = devices
        self.memory = memory
        self.logs = logs
        self.navigation = navigation
    }

    var runs: [Run] { repository.runs }
    var leftovers: [RunRecord] { repository.leftovers }
    var isRefreshingDevices: Bool { devices.isRefreshing }

    func run(for stream: LogStream) -> Run? {
        repository.runs.first { $0.stream.id == stream.id }
    }

    /// The newest active Run of a Run Configuration, optionally on one Device.
    func activeRun(_ configuration: RunConfiguration, of project: Project, on device: Device.ID? = nil) -> Run? {
        repository.active.last { run in
            run.project.id == project.id && run.configuration.id == configuration.id
                && (device == nil || run.device?.id == device)
        }
    }

    /// The primary action: restart what is running, else start.
    func play(_ configuration: RunConfiguration, of project: Project) async {
        if let active = activeRun(configuration, of: project) {
            await restart(active)
        } else {
            await startAnother(configuration, of: project)
        }
    }

    func startAnother(_ configuration: RunConfiguration, of project: Project) async {
        guard configuration.needsDevice else { return begin(configuration, of: project, on: nil) }
        choice = Choice(project: project, configuration: configuration)
        selectedDeviceID = memory.deviceID(for: configuration, of: project)
        await devices.refresh()
        if !compatibleDevices.contains(where: { $0.id == selectedDeviceID }) {
            selectedDeviceID = compatibleDevices.first?.id
        }
    }

    var compatibleDevices: [Device] {
        guard let configuration = choice?.configuration else { return [] }
        return devices.byRecentUse(devices.devices.filter { $0.isReady && configuration.supports($0) })
    }

    /// The Run that the chosen Device would restart.
    var runOnSelectedDevice: Run? {
        guard let choice, let selectedDeviceID else { return nil }
        return activeRun(choice.configuration, of: choice.project, on: selectedDeviceID)
    }

    /// Installing again replaces the app under an older Run of the same Project.
    var replacementWarning: String? {
        guard let choice, let selectedDeviceID,
              repository.active.contains(where: {
                  $0.project.id == choice.project.id && $0.device?.id == selectedDeviceID
              })
        else { return nil }
        return "A new Run on this Device installs over the app. The older Run's hot reload and logs will target an app that is no longer there."
    }

    /// Confirms the Device chooser, restarting the Run there unless `asNew`.
    func confirm(asNew: Bool) async {
        guard let choice, let device = compatibleDevices.first(where: { $0.id == selectedDeviceID }) else { return }
        let existing = asNew ? nil : runOnSelectedDevice
        self.choice = nil
        memory.remember(device.id, for: choice.configuration, of: choice.project)
        if let existing {
            await restart(existing)
        } else {
            begin(choice.configuration, of: choice.project, on: device)
        }
    }

    func restart(_ run: Run) async {
        if let device = run.device { devices.markUsed(device.id) }
        await repository.restart(run, of: run.project)
        navigation.section = .logs
    }

    func stop(_ run: Run) async {
        await repository.stop(run)
    }

    func showLog(of run: Run) {
        run.markSeen()
        logs.selectedID = run.stream.id
        navigation.section = .logs
    }

    func stopLeftovers() async {
        await repository.stopLeftovers()
    }

    func ignoreLeftovers() {
        repository.ignoreLeftovers()
    }

    func begin(_ configuration: RunConfiguration, of project: Project, on device: Device?) {
        lastRun.remember(.init(
            projectID: project.id, configurationID: configuration.id,
            title: "\(project.name) · \(configuration.name)", deviceID: device?.id, deviceName: device?.name))
        if let device { devices.markUsed(device.id) }
        repository.start(configuration, of: project, on: device)
        navigation.section = .logs
    }
}
