import Foundation
import Observation
import OSLog

/// Source of truth for `AppSettings`.
@MainActor
@Observable
final class SettingsRepository {
    private(set) var settings: AppSettings
    /// Set when the saved settings could not be read, so the UI can say so.
    private(set) var loadError: StoreError?
    /// False until the user finished Onboarding (US-002).
    private(set) var hasSavedSettings: Bool

    private let store: JSONStore<AppSettings>

    init(directory: URL) {
        let store = JSONStore<AppSettings>(directory: directory, name: "settings")
        self.store = store
        hasSavedSettings = store.exists
        do {
            settings = try store.load() ?? AppSettings()
        } catch {
            settings = AppSettings()
            loadError = error
            Logger(subsystem: "io.luisribeiroo.cleat", category: "settings").error("\(error.message)")
        }
    }

    func save(_ updated: AppSettings) -> Result<Void, StoreError> {
        do {
            try store.save(updated)
        } catch {
            return .failure(error)
        }
        settings = updated
        hasSavedSettings = true
        loadError = nil
        return .success(())
    }
}
