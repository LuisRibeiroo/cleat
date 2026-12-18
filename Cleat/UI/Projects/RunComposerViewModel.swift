import Foundation
import Observation

/// The choices of the Project screen: which Run Configuration, on which Device, with what.
@MainActor
@Observable
final class RunComposerViewModel {
    /// A Run Configuration started before, and where.
    struct Recent: Identifiable {
        let configuration: RunConfiguration
        let deviceID: Device.ID?
        let deviceName: String?

        var id: RunConfiguration.ID { configuration.id }
    }

    private static let recentCount = 4

    private var pickedConfigurations: [Project.ID: RunConfiguration.ID] = [:]
    private var pickedDevices: [Project.ID: Device.ID] = [:]
    /// Extra Arguments as typed while they cannot be saved, such as with a quote still open.
    private var unsaved: [String: String] = [:]

    private let projects: ProjectsViewModel
    let runs: RunsViewModel
    private let deviceActions: DeviceActionsViewModel
    private let lastRun: LastRunRepository

    init(projects: ProjectsViewModel, runs: RunsViewModel, deviceActions: DeviceActionsViewModel,
         lastRun: LastRunRepository) {
        self.projects = projects
        self.runs = runs
        self.deviceActions = deviceActions
        self.lastRun = lastRun
    }

    func composer(for project: Project) -> RunComposer? {
        RunComposer(
            configurations: projects.composableConfigurations(for: project),
            selected: pickedConfigurations[project.id] ?? recentRuns(of: project).first?.configurationID)
    }

    func select(_ id: RunConfiguration.ID, in project: Project) {
        pickedConfigurations[project.id] = id
    }

    // MARK: Device

    /// The one picked here, else the last one of this Run Configuration, else the first ready.
    func device(for configuration: RunConfiguration, of project: Project) -> Device? {
        guard configuration.needsDevice else { return nil }
        let ready = runs.readyDevices(for: configuration)
        let wanted = [pickedDevices[project.id], runs.lastDevice(for: configuration, of: project)]
        return wanted.lazy.compactMap { id in ready.first { $0.id == id } }.first ?? ready.first
    }

    func selectDevice(_ id: Device.ID, in project: Project) {
        pickedDevices[project.id] = id
    }

    func boot(_ device: Device) async {
        await deviceActions.request(.boot, on: device)
    }

    /// What is happening to the Devices being booted, and why a boot failed.
    func bootStatus(for configuration: RunConfiguration) -> [(name: String, progress: String?, error: String?)] {
        runs.allDevices.filter(configuration.supports).compactMap { device in
            let progress = deviceActions.progress(for: device.id), error = deviceActions.error(for: device.id)
            return progress == nil && error == nil ? nil : (device.name, progress, error)
        }
    }

    // MARK: Extra Arguments

    func argumentsText(_ configuration: RunConfiguration, of project: Project) -> String {
        unsaved[configuration.memoryKey(in: project)] ?? runs.extraArguments(for: configuration, of: project)
    }

    /// Saved as typed, so that Run never starts without the last words.
    func setArguments(_ text: String, for configuration: RunConfiguration, of project: Project) {
        let isSaved = runs.setExtraArguments(text, for: configuration, of: project)
        unsaved[configuration.memoryKey(in: project)] = isSaved ? nil : text
    }

    func argumentsProblem(_ configuration: RunConfiguration, of project: Project) -> String? {
        unsaved[configuration.memoryKey(in: project)].flatMap(runs.extraArgumentsProblem)
            ?? runs.extraArgumentsError
    }

    // MARK: Run

    /// The Run that pressing Run would restart.
    func runToRestart(_ configuration: RunConfiguration, of project: Project) -> Run? {
        let device = device(for: configuration, of: project)
        if configuration.needsDevice && device == nil { return nil }
        return runs.activeRun(configuration, of: project, on: device?.id)
    }

    func canRun(_ configuration: RunConfiguration, of project: Project) -> Bool {
        (!configuration.needsDevice || device(for: configuration, of: project) != nil)
            && unsaved[configuration.memoryKey(in: project)] == nil
    }

    func run(_ configuration: RunConfiguration, of project: Project, asNew: Bool) async {
        guard canRun(configuration, of: project) else { return }
        _ = await runs.launch(
            configuration, of: project, on: device(for: configuration, of: project), asNew: asNew)
    }

    // MARK: Recents

    /// What ran from the folder in use: a worktree has its own history.
    private func recentRuns(of project: Project) -> [LastRunRepository.LastRun] {
        lastRun.recent.filter { $0.projectID == project.id && $0.checkout == project.linkedPath }
    }

    func recents(of project: Project) -> [Recent] {
        let known = projects.composableConfigurations(for: project).filter(\.isComposable)
        let found = recentRuns(of: project).compactMap { record in
            known.first { $0.id == record.configurationID }
                .map { Recent(configuration: $0, deviceID: record.deviceID, deviceName: record.deviceName) }
        }
        return Array(found.prefix(Self.recentCount))
    }

    /// Starts it on its last Device. When that one is not ready, it is only selected, for the user
    /// to pick another.
    func runAgain(_ recent: Recent, of project: Project) async {
        let configuration = recent.configuration
        select(configuration.id, in: project)
        if let id = recent.deviceID { selectDevice(id, in: project) }
        if configuration.needsDevice {
            await runs.refreshDevices()
            guard runs.readyDevices(for: configuration).contains(where: { $0.id == recent.deviceID }) else { return }
        }
        await run(configuration, of: project, asNew: false)
    }
}
