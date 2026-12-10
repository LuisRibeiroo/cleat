import AppKit
import Observation

/// What the menu bar item shows and does.
@MainActor
@Observable
final class MenuViewModel {
    /// The Cleat glyph, with a badge for each other state. Each badge has its own shape, so the
    /// state does not depend on color.
    enum Icon: CaseIterable {
        case idle, starting, running, failed

        /// SF Symbol drawn beside the glyph.
        var badge: String? {
            switch self {
            case .idle: nil
            case .starting: "arrow.triangle.2.circlepath"
            case .running: "play.fill"
            case .failed: "exclamationmark.triangle.fill"
            }
        }

        var title: String {
            switch self {
            case .idle: "Cleat"
            case .starting: "Cleat, a Run is starting"
            case .running: "Cleat, a Run is running"
            case .failed: "Cleat, a Run failed"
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
    }

    let sources: Sources
    @ObservationIgnored private var observer: (any NSObjectProtocol)?

    init(sources: Sources) {
        self.sources = sources
    }

    /// Refreshes Devices each time the menu opens; the cached list shows meanwhile (FR-5).
    func start() {
        observer = NotificationCenter.default.addObserver(
            forName: NSMenu.didBeginTrackingNotification, object: nil, queue: .main
        ) { [weak self] notification in
            // Posted on the main thread, where menus live.
            nonisolated(unsafe) let object = notification.object
            MainActor.assumeIsolated {
                let menu = object as? NSMenu
                // Menus of the window also post this; only the menu bar item's has these.
                guard let menu, menu.supermenu == nil, menu.indexOfItem(withTitle: "Quit Cleat") >= 0
                else { return }
                Task { await self?.opened() }
            }
        }
    }

    private func opened() async {
        if let last = sources.lastRun.last { await sources.projects.load(last.projectID) }
        await sources.devices.refresh()
    }

    var icon: Icon {
        let runs = sources.runs.runs
        if runs.contains(where: { $0.isUnseenFailure }) { return .failed }
        if runs.contains(where: { $0.state == .starting }) { return .starting }
        return runs.contains(where: { $0.state == .running }) ? .running : .idle
    }

    var activeRuns: [Run] { sources.runs.active }
    var failedRuns: [Run] { sources.runs.runs.filter(\.isUnseenFailure) }
    var recordings: [Recording] { sources.recordings.active }

    var runningDevices: [Device] { sources.devices.devices.filter(\.isReady) }
    var bootableDevices: [Device] {
        sources.devices.devices.filter { DeviceAction.available(for: $0).contains(.boot) }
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

    func stopRecording(_ recording: Recording) async {
        await sources.recordings.stop(recording)
    }

    var lastRun: LastRunRepository.LastRun? { sources.lastRun.last }

    /// Starts it at once on its last Device. False when the window is needed, to pick a Device
    /// or to say why nothing happened.
    func runAgain() async -> Bool {
        guard let last = lastRun else { return true }
        await sources.projects.load(last.projectID)
        sources.navigation.section = .projects
        guard let project = sources.projects.projects.first(where: { $0.id == last.projectID }),
              let configuration = sources.projects.configurations(for: project.id)
                .first(where: { $0.id == last.configurationID })
        else { return false }
        sources.projects.selectedID = project.id
        await sources.devices.refresh()
        let device = sources.devices.devices.first { $0.id == last.deviceID && $0.isReady }
        if configuration.needsDevice && device == nil {
            await sources.runsModel.startAnother(configuration, of: project)
            return false
        }
        sources.runsModel.begin(configuration, of: project, on: device)
        return true
    }

    func showLog(of run: Run) {
        run.markSeen()
        sources.runsModel.showLog(of: run)
    }
}
