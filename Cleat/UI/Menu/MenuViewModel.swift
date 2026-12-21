import AppKit
import Observation

/// What the menu bar item shows and does.
@MainActor
@Observable
final class MenuViewModel {
    /// The Cleat glyph, with a badge for each other state. Each badge has its own shape, so the
    /// state does not depend on color.
    enum Icon: CaseIterable {
        case idle, starting, running, failed, update

        /// SF Symbol drawn beside the glyph.
        var badge: String? {
            switch self {
            case .idle: nil
            case .starting: "arrow.triangle.2.circlepath"
            case .running: "play.fill"
            case .failed: "exclamationmark.triangle.fill"
            case .update: "arrow.down.circle.fill"
            }
        }

        var title: String {
            switch self {
            case .idle: "Cleat"
            case .starting: "Cleat, a Run is starting"
            case .running: "Cleat, a Run is running"
            case .failed: "Cleat, a Run failed"
            case .update: "Cleat, an update is available"
            }
        }
    }

    struct Sources {
        let runs: RunRepository
        let runsModel: RunsViewModel
        let devices: DeviceRepository
        let deviceActions: DeviceActionsViewModel
        let recordings: RecordingRepository
        let lastRun: LastRunRepository
        let projects: ProjectsViewModel
        let navigation: WindowNavigation
        /// Nil only where there is nothing to update, as in tests of the menu.
        var updates: UpdatesViewModel?
    }

    let sources: Sources

    init(sources: Sources) {
        self.sources = sources
    }

    /// Refreshes Devices each time the popover opens; the cached list shows meanwhile (FR-5).
    func opened() async {
        if let last = sources.lastRun.last { await sources.projects.load(last.projectID) }
        await sources.devices.refresh()
    }

    /// What the popover's header says: how many Devices and Runs are up.
    var summary: String {
        let devices = runningDevices.count
        let runs = activeRuns.count
        let deviceText = "\(devices) Device\(devices == 1 ? "" : "s") running"
        return runs == 0 ? "\(deviceText) · no Run active" : "\(deviceText) · \(runs) Run\(runs == 1 ? "" : "s") active"
    }

    var icon: Icon {
        let runs = sources.runs.runs
        if runs.contains(where: { $0.isUnseenFailure }) { return .failed }
        if runs.contains(where: { $0.state == .starting }) { return .starting }
        if runs.contains(where: { $0.state == .running }) { return .running }
        return sources.updates?.available == nil ? .idle : .update
    }

    /// This app's version, as the header shows it.
    var version: String? { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String }
    var hasUpdate: Bool { sources.updates?.available != nil }

    var activeRuns: [Run] { sources.runs.active }
    var failedRuns: [Run] { sources.runs.runs.filter(\.isUnseenFailure) }
    var recordings: [Recording] { sources.recordings.active }

    var runningDevices: [Device] { sources.devices.byRecentUse(sources.devices.devices.filter(\.isReady)) }
    var bootableDevices: [Device] {
        sources.devices.byRecentUse(sources.devices.devices.filter { DeviceAction.available(for: $0).contains(.boot) })
    }

    func progress(for device: Device) -> String? {
        sources.deviceActions.progress(for: device.id)
    }

    var deviceErrors: [(device: Device, message: String)] {
        sources.devices.devices.compactMap { device in
            sources.deviceActions.error(for: device.id).map { (device, $0) }
        }
    }

    func perform(_ action: DeviceAction, on device: Device) async {
        await sources.deviceActions.request(action, on: device)
    }

    /// False when the window did not come forward; the row then says why.
    func show(_ device: Device) async -> Bool {
        await sources.deviceActions.show(device)
    }

    func stopRecording(_ recording: Recording) async {
        await sources.recordings.stop(recording)
    }

    var lastRun: LastRunRepository.LastRun? { sources.lastRun.last }

    /// Starts it at once on its last Device. False when the window is needed, to pick a Device
    /// or to say why nothing happened.
    func runAgain() async -> Bool {
        guard let last = lastRun else { return true }
        sources.navigation.section = .projects
        // Its worktree may be gone by now, and then there is nothing to run again.
        guard let project = await sources.projects.project(last.projectID, checkout: last.checkout) else { return false }
        await sources.projects.load(project)
        guard let configuration = sources.projects.composableConfigurations(for: project)
            .first(where: { $0.id == last.configurationID })
        else { return false }
        sources.projects.show(project)
        await sources.devices.refresh()
        let device = sources.devices.devices.first { $0.id == last.deviceID && $0.isReady }
        if configuration.needsDevice && device == nil {
            await sources.runsModel.startAnother(configuration, of: project)
            return false
        }
        sources.runsModel.begin(configuration, of: project, on: device)
        return true
    }

    /// Where a Device with nothing to do from the popover is shown.
    func showDevices() {
        sources.navigation.section = .devices
    }

    func showLog(of run: Run) {
        run.markSeen()
        sources.runsModel.showLog(of: run)
    }
}
