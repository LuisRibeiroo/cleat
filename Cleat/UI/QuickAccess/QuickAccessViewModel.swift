import AppKit
import Foundation
import Observation

/// What the floating Cleat shows and does: whether it is on screen, the dot on it, and the
/// Run its menu acts on.
@MainActor
@Observable
final class QuickAccessViewModel {
    /// What the menu is about: the active Run, else one that failed unseen, else the last Run.
    enum Target {
        case active(Run)
        case failed(Run)
        case last(LastRunRepository.LastRun)
        case none
    }

    let menu: MenuViewModel
    let preferences: PreferencesViewModel

    var edge = DockEdge.right
    /// Every size of the handle, at the size chosen in Settings.
    var metrics: HandleMetrics { HandleMetrics(size: preferences.quickAccessSize) }
    /// The pointer is over the handle: the cable is out.
    var isHovering = false
    var isMenuOpen = false
    /// Set by the controller: bring the window forward, or open Settings.
    var openWindow: () -> Void = {}
    var openSettings: () -> Void = {}
    /// A debug launch can force the setting without saving it.
    var visibilityOverride: QuickAccessVisibility?

    private var pinnedRunID: Run.ID?

    init(menu: MenuViewModel, preferences: PreferencesViewModel) {
        self.menu = menu
        self.preferences = preferences
    }

    var visibility: QuickAccessVisibility { visibilityOverride ?? preferences.quickAccess }
    var isVisible: Bool { visibility.isShown(hasActiveRun: !menu.activeRuns.isEmpty) }

    /// The menu's switch: on is Always, off goes back to the mode before it. So it can be off
    /// while the floating Cleat is on screen for an active Run.
    var isSwitchedOn: Bool {
        get { visibility == .always }
        set { preferences.quickAccess = newValue ? .always : preferences.quickAccessBeforeAlways }
    }

    var activeRuns: [Run] { menu.activeRuns }

    var target: Target {
        if let run = shownRun { return .active(run) }
        if let failed = menu.failedRuns.max(by: { $0.startedAt < $1.startedAt }) { return .failed(failed) }
        if let last = menu.lastRun { return .last(last) }
        return .none
    }

    /// The pinned Run while it is active, else the newest active one.
    private var shownRun: Run? {
        if let pinned = activeRuns.first(where: { $0.id == pinnedRunID }) { return pinned }
        return activeRuns.max(by: { $0.startedAt < $1.startedAt })
    }

    /// The dot on the handle. The menu bar icon already ranks the states.
    var status: MenuViewModel.Icon { menu.icon }

    // MARK: The app and its log

    /// The Project the menu is about.
    var projectID: Project.ID? {
        switch target {
        case let .active(run), let .failed(run): run.project.id
        case let .last(last): last.projectID
        case .none: nil
        }
    }

    /// Its app icon, when it has one.
    var icon: NSImage? { projectID.flatMap { menu.sources.projects.icons[$0] } }

    func loadIcon() async {
        let projects = menu.sources.projects
        guard let id = projectID, let project = projects.projects.first(where: { $0.id == id }) else { return }
        await projects.loadIcon(for: project)
    }

    /// The Run whose log the menu shows: the one it acts on, or the newest start of the last
    /// Run Configuration when this session still has it.
    private var logRun: Run? {
        switch target {
        case let .active(run), let .failed(run):
            return run
        case let .last(last):
            return menu.sources.runs.runs.last {
                $0.project.id == last.projectID && $0.configuration.id == last.configurationID
            }
        case .none:
            return nil
        }
    }

    private var hasFileHistory = false

    /// Whether the Project has any log to open: a Run of it in this session (its Log Stream is
    /// kept until closed), or a Log File in its folder.
    var hasLogHistory: Bool {
        guard let id = projectID else { return false }
        return hasFileHistory || menu.sources.runs.runs.contains { $0.project.id == id }
    }

    /// Looks for Log Files of the Project on disk.
    func loadLogHistory() async {
        let projects = menu.sources.projects
        guard let id = projectID, let project = projects.projects.first(where: { $0.id == id }) else {
            hasFileHistory = false
            return
        }
        let root = preferences.logFolder
        let folder = LogFileStore.folderName(project.name)
        hasFileHistory = await Task.detached { LogFileStore.hasFiles(in: root, folder: folder) }.value
    }

    /// Its last lines, for the preview; empty when there is no log to show.
    var logPreview: [LogLine] {
        guard let stream = logRun?.stream else { return [] }
        // The buffer is not observed itself; its revision changes with it.
        _ = stream.revision
        return stream.buffer.tail(LayoutSize.logPreviewLines)
    }

    /// Opens the full log in the window.
    func showLog() {
        if let run = logRun {
            menu.showLog(of: run)
        } else {
            menu.sources.navigation.section = .logs
        }
        isMenuOpen = false
        openWindow()
    }

    func nextRun() {
        let runs = activeRuns.sorted { $0.startedAt < $1.startedAt }
        guard runs.count > 1, let shown = shownRun, let index = runs.firstIndex(where: { $0.id == shown.id })
        else { return }
        pinnedRunID = runs[(index + 1) % runs.count].id
    }

    func reload(_ run: Run, fullRestart: Bool) async {
        await run.reload(fullRestart: fullRestart)
    }

    func stop(_ run: Run) async {
        await menu.sources.runsModel.stop(run)
    }

    func dismiss(_ run: Run) {
        run.markSeen()
    }

    func runAgain() async {
        if await !menu.runAgain() { openWindow() }
    }
}
