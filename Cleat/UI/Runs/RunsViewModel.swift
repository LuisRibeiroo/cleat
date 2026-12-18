import Foundation
import Observation

@MainActor
@Observable
final class RunsViewModel {
    /// A Run Configuration waiting for the user to pick a Device.
    struct Choice: Identifiable {
        let project: Project
        let configuration: RunConfiguration

        var id: String { "\(project.checkoutKey)|\(configuration.id)" }
    }

    var choice: Choice?
    var selectedDeviceID: Device.ID?
    /// The last failed save of Extra Arguments.
    private(set) var extraArgumentsError: String?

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
            run.project.checkoutKey == project.checkoutKey && run.configuration.id == configuration.id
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
        guard configuration.needsDevice else {
            begin(configuration, of: project, on: nil)
            return
        }
        choice = Choice(project: project, configuration: configuration)
        selectedDeviceID = memory.deviceID(for: configuration, of: project)
        await devices.refresh()
        if !compatibleDevices.contains(where: { $0.id == selectedDeviceID }) {
            selectedDeviceID = compatibleDevices.first?.id
        }
    }

    var compatibleDevices: [Device] {
        choice.map { readyDevices(for: $0.configuration) } ?? []
    }

    /// The Devices a Run Configuration can start on now, the most recently used first.
    func readyDevices(for configuration: RunConfiguration) -> [Device] {
        devices.byRecentUse(devices.devices.filter { $0.isReady && configuration.supports($0) })
    }

    /// The Virtual Devices that would take it once booted.
    func bootableDevices(for configuration: RunConfiguration) -> [Device] {
        devices.byRecentUse(devices.devices.filter {
            configuration.supports($0) && DeviceAction.available(for: $0).contains(.boot)
        })
    }

    var allDevices: [Device] { devices.devices }

    func refreshDevices() async {
        await devices.refresh()
    }

    /// The Run that the chosen Device would restart.
    var runOnSelectedDevice: Run? {
        guard let choice, let selectedDeviceID else { return nil }
        return activeRun(choice.configuration, of: choice.project, on: selectedDeviceID)
    }

    /// Installing again replaces the app under an older Run of the same Project.
    var replacementWarning: String? {
        guard let choice, let selectedDeviceID, !choice.configuration.attaches else { return nil }
        return replacementWarning(of: choice.project, on: selectedDeviceID)
    }

    func replacementWarning(of project: Project, on device: Device.ID) -> String? {
        guard repository.active.contains(where: { $0.project.id == project.id && $0.device?.id == device })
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

    @discardableResult
    func restart(_ run: Run) async -> Run {
        if let device = run.device { devices.markUsed(device.id) }
        let restarted = await repository.restart(run, of: run.project)
        navigation.section = .logs
        return restarted
    }

    /// The Device last chosen for a Run Configuration.
    func lastDevice(for configuration: RunConfiguration, of project: Project) -> Device.ID? {
        memory.deviceID(for: configuration, of: project)
    }

    /// Starts a Run for a caller that has already chosen the Device (the command line), or restarts
    /// the one already on that Device unless `asNew`.
    func launch(_ configuration: RunConfiguration, of project: Project, on device: Device?, asNew: Bool) async -> Run {
        if let device { memory.remember(device.id, for: configuration, of: project) }
        if !asNew, let existing = activeRun(configuration, of: project, on: device?.id) {
            return await restart(existing)
        }
        return begin(configuration, of: project, on: device)
    }

    func extraArguments(for configuration: RunConfiguration, of project: Project) -> String {
        repository.extraArguments(for: configuration, of: project)
    }

    /// Why `text` cannot be used as Extra Arguments.
    func extraArgumentsProblem(_ text: String) -> String? {
        text.shellWords == nil ? "Close the open quote, or remove the last backslash." : nil
    }

    /// Returns whether they were saved.
    @discardableResult
    func setExtraArguments(_ text: String, for configuration: RunConfiguration, of project: Project) -> Bool {
        guard extraArgumentsProblem(text) == nil else { return false }
        switch repository.setExtraArguments(text, for: configuration, of: project) {
        case .success:
            extraArgumentsError = nil
            return true
        case let .failure(error):
            extraArgumentsError = error.message
            return false
        }
    }

    func stop(_ run: Run) async {
        await repository.stop(run)
    }

    func showLog(of run: Run) {
        run.markSeen()
        logs.reveal(run.stream.id)
        navigation.section = .logs
    }

    func stopLeftovers() async {
        await repository.stopLeftovers()
    }

    func ignoreLeftovers() {
        repository.ignoreLeftovers()
    }

    @discardableResult
    func begin(_ configuration: RunConfiguration, of project: Project, on device: Device?) -> Run {
        lastRun.remember(.init(
            projectID: project.id, configurationID: configuration.id,
            title: project.title(running: configuration), deviceID: device?.id, deviceName: device?.name,
            checkout: project.linkedPath))
        if let device { devices.markUsed(device.id) }
        let run = repository.start(configuration, of: project, on: device)
        navigation.section = .logs
        return run
    }
}
