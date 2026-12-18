import AppKit
import Foundation
import Observation

/// What the floating Cleat shows and does: whether it is on screen, the dot on it, and the
/// Run its menu acts on.
@MainActor
@Observable
final class QuickAccessViewModel {
    /// What the menu is about: the Run of the shown tab, active or failed, else the last Run.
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
    /// Opening holds the shown tab, so a Run failing or starting does not switch it away.
    var isMenuOpen = false {
        didSet { heldRunID = isMenuOpen ? shownRun?.id : nil }
    }
    /// Set by the controller: bring the window forward, or open Settings.
    var openWindow: () -> Void = {}
    var openSettings: () -> Void = {}
    /// A debug launch can force the setting without saving it.
    var visibilityOverride: QuickAccessVisibility?

    /// The tab the user picked.
    private var selectedRunID: Run.ID?
    private var heldRunID: Run.ID?

    init(menu: MenuViewModel, preferences: PreferencesViewModel) {
        self.menu = menu
        self.preferences = preferences
    }

    var visibility: QuickAccessVisibility { visibilityOverride ?? preferences.quickAccess }
    var isVisible: Bool {
        visibility.isShown(hasActiveRun: !menu.activeRuns.isEmpty, hasFailure: hasUndismissedFailure)
    }

    /// The menu's switch: on is Always, off goes back to the mode before it. So it can be off
    /// while the floating Cleat is on screen for an active Run.
    var isSwitchedOn: Bool {
        get { visibility == .always }
        set { preferences.quickAccess = newValue ? .always : preferences.quickAccessBeforeAlways }
    }

    // MARK: Tabs

    /// The Runs the menu holds a tab for: the active ones, and each failed one until dismissed.
    var listedRuns: [Run] {
        menu.sources.runs.runs
            .filter { $0.state.isActive || $0.isUndismissedFailure }
            .sorted { $0.tabOrder < $1.tabOrder }
    }

    /// With a single Run there is nothing to switch to.
    var hasTabs: Bool { listedRuns.count > 1 }

    /// The picked tab, else the one held while the menu is open, else the newest active Run,
    /// else the newest failure.
    var shownRun: Run? {
        let runs = listedRuns
        let newest = { (runs: [Run]) in runs.max { $0.startedAt < $1.startedAt } }
        return runs.first { $0.id == selectedRunID }
            ?? runs.first { $0.id == heldRunID }
            ?? newest(runs.filter(\.state.isActive))
            ?? newest(runs)
    }

    var target: Target {
        if let run = shownRun { return run.state.isActive ? .active(run) : .failed(run) }
        if let last = menu.lastRun { return .last(last) }
        return .none
    }

    private var hasUndismissedFailure: Bool { listedRuns.contains(where: \.isUndismissedFailure) }

    /// The dot on the handle. The menu bar icon already ranks the states; here a failure stays
    /// until dismissed, also after its log was read.
    var status: MenuViewModel.Icon { hasUndismissedFailure ? .failed : menu.icon }

    func select(_ run: Run) {
        selectedRunID = run.id
    }

    /// The tab that takes the place of `run`'s when it goes: the one before it, else the next.
    private func neighbour(of run: Run) -> Run? {
        let runs = listedRuns
        guard let index = runs.firstIndex(where: { $0.id == run.id }) else { return nil }
        return index > 0 ? runs[index - 1] : runs.dropFirst().first
    }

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

    func icon(of run: Run) -> NSImage? { menu.sources.projects.icons[run.project.id] }

    func loadTabIcons() async {
        for run in listedRuns { await menu.sources.projects.loadIcon(for: run.project) }
    }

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
                    && $0.project.linkedPath == last.checkout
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

    func reload(_ run: Run, fullRestart: Bool) async {
        await run.reload(fullRestart: fullRestart)
    }

    func stop(_ run: Run) async {
        let wasShown = shownRun?.id == run.id
        let next = neighbour(of: run)
        let selection = selectedRunID
        await menu.sources.runsModel.stop(run)
        // Unless the user picked another tab meanwhile.
        if wasShown && selectedRunID == selection { selectedRunID = next?.id }
    }

    func dismiss(_ run: Run) {
        if shownRun?.id == run.id { selectedRunID = neighbour(of: run)?.id }
        run.dismiss()
    }

    /// Starts a failed Run again, in the same tab, without switching to it.
    func rerun(_ run: Run) async {
        // A second click finds it already replaced.
        guard listedRuns.contains(where: { $0.id == run.id }) else { return }
        let wasShown = shownRun?.id == run.id
        let restarted = await menu.sources.runsModel.restart(run)
        if wasShown { selectedRunID = restarted.id }
    }

    func runAgain() async {
        if await !menu.runAgain() { openWindow() }
    }
}
