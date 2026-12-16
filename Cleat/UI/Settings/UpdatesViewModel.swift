import AppKit
import Observation

/// Updates: the check, the install, and the question asked before it.
@MainActor
@Observable
final class UpdatesViewModel {
    let check: Command<AvailableUpdate?, UpdateError>
    let install: Command<Void, UpdateError>

    private let repository: UpdateRepository
    private let settings: SettingsRepository
    private let runs: RunRepository
    /// A version is offered once per launch, so a later check does not ask again.
    private var offered: AppVersion?

    init(repository: UpdateRepository, settings: SettingsRepository, runs: RunRepository) {
        self.repository = repository
        self.settings = settings
        self.runs = runs
        check = Command { await repository.check() }
        install = Command { await repository.install() }
    }

    var available: AvailableUpdate? { repository.available }
    var source: InstallSource { repository.source }
    var isBusy: Bool { check.isRunning || install.isRunning }

    /// One line for Settings: what is happening, or what the last check found.
    var status: String {
        if install.isRunning { return "Downloading and checking the update…" }
        if check.isRunning { return "Checking…" }
        if let error = install.error ?? check.error { return error.localizedDescription }
        if let update = available { return "Cleat \(update.version) is available. This is \(repository.current)." }
        guard let checked = repository.lastChecked else { return "Cleat \(repository.current). Not checked yet." }
        return "Cleat \(repository.current) is the latest. Checked at \(checked.formatted(date: .omitted, time: .shortened))."
    }

    /// From the button: checks, and says so when there is nothing newer.
    func checkNow() async {
        install.reset()
        await check.execute()
    }

    /// On launch and once a day, while Auto update is on: checks, and asks about a version not
    /// offered yet.
    func autoCheck() async {
        guard settings.settings.autoUpdate else { return }
        await check.execute()
        guard let update = available, offered != update.version else { return }
        offered = update.version
        await offerInstall()
    }

    /// Asks, then installs and quits. A Homebrew install only gets the command to run.
    func offerInstall() async {
        guard let update = available else { return }
        guard source == .direct else {
            UpdateConfirmation.showsHomebrewCommand(for: update)
            return
        }
        guard UpdateConfirmation.confirms(update, stopping: runs.active) else { return }
        await install.execute()
        if let error = install.error {
            UpdateConfirmation.report(error)
            return
        }
        // The user was asked about the Runs just now: quitting does not ask again.
        AppDelegate.isInstallingUpdate = true
        NSApp.terminate(nil)
    }
}
