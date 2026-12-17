import AppKit
import Observation

/// The settings that are not Tool Paths.
@MainActor
@Observable
final class PreferencesViewModel {
    private let settings: SettingsRepository
    private let logs: LogRepository
    private let loginItems: LoginItemService
    private(set) var loginItem: LoginItemStatus
    private(set) var loginItemError: String?
    private(set) var saveError: String?
    private(set) var folderError: String?

    init(settings: SettingsRepository, logs: LogRepository, loginItems: LoginItemService = LoginItemService()) {
        self.settings = settings
        self.logs = logs
        self.loginItems = loginItems
        loginItem = loginItems.status()
    }

    var opensAtLogin: Bool {
        get { loginItem != .off }
        set {
            do {
                try loginItems.setEnabled(newValue)
                loginItemError = nil
            } catch {
                loginItemError = "macOS did not change the login item: \(error.localizedDescription)"
            }
            refreshLoginItem()
        }
    }

    func refreshLoginItem() {
        loginItem = loginItems.status()
    }

    func openLoginItems() {
        loginItems.openSystemSettings()
    }

    var bufferMegabytes: Int {
        get { settings.settings.logBufferMegabytes }
        set {
            let range = AppSettings.logBufferRange
            save { $0.logBufferMegabytes = min(max(newValue, range.lowerBound), range.upperBound) }
            logs.applyCapacity()
        }
    }

    var appearance: AppearancePreference {
        get { settings.settings.appearance }
        set {
            save { $0.appearance = newValue }
            applyAppearance()
        }
    }

    /// Sets the look of every window and of the menu bar popover.
    func applyAppearance() {
        NSApp.appearance = appearance.appearance
    }

    var autoUpdate: Bool {
        get { settings.settings.autoUpdate }
        set { save { $0.autoUpdate = newValue } }
    }

    var quickAccess: QuickAccessVisibility {
        get { settings.settings.quickAccess }
        set { save { $0.showQuickAccess(newValue) } }
    }

    var quickAccessBeforeAlways: QuickAccessVisibility { settings.settings.quickAccessBeforeAlways }

    var quickAccessSize: HandleSize {
        get { settings.settings.quickAccessSize }
        set { save { $0.quickAccessSize = newValue } }
    }

    /// Where the floating Cleat sits on a display; the right edge, halfway, until it is moved.
    func placement(onDisplay id: String) -> DockPlacement {
        settings.settings.dockPlacements[id] ?? DockPlacement()
    }

    func setPlacement(_ placement: DockPlacement, onDisplay id: String) {
        save { $0.dockPlacements[id] = placement }
    }

    var captureFolder: String {
        get { settings.settings.captureFolder }
        set { save { $0.captureFolder = newValue } }
    }

    var logFolder: String {
        get { settings.settings.logFolder }
        set { save { $0.logFolder = newValue } }
    }

    var logRetentionDays: Int {
        get { settings.settings.logRetentionDays }
        set {
            let range = AppSettings.logRetentionRange
            save { $0.logRetentionDays = min(max(newValue, range.lowerBound), range.upperBound) }
        }
    }

    func showInFinder(_ folder: String) {
        let opened = NSWorkspace.shared.open(URL(filePath: folder, directoryHint: .isDirectory))
        folderError = opened ? nil : "There is no folder at \(folder) yet."
    }

    private func save(_ change: (inout AppSettings) -> Void) {
        var updated = settings.settings
        change(&updated)
        if case let .failure(error) = settings.save(updated) {
            saveError = error.message
        } else {
            saveError = nil
        }
    }
}
