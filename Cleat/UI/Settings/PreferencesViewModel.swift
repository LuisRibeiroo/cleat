import Observation

/// The settings that are not Tool Paths.
@MainActor
@Observable
final class PreferencesViewModel {
    private let settings: SettingsRepository
    private let logs: LogRepository
    private(set) var saveError: String?

    init(settings: SettingsRepository, logs: LogRepository) {
        self.settings = settings
        self.logs = logs
    }

    var bufferMegabytes: Int {
        get { settings.settings.logBufferMegabytes }
        set {
            let range = AppSettings.logBufferRange
            save { $0.logBufferMegabytes = min(max(newValue, range.lowerBound), range.upperBound) }
            logs.applyCapacity()
        }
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
