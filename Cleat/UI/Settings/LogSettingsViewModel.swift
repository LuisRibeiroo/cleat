import Observation

@MainActor
@Observable
final class LogSettingsViewModel {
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
            var updated = settings.settings
            let range = AppSettings.logBufferRange
            updated.logBufferMegabytes = min(max(newValue, range.lowerBound), range.upperBound)
            if case let .failure(error) = settings.save(updated) {
                saveError = error.message
            } else {
                saveError = nil
                logs.applyCapacity()
            }
        }
    }
}
