import Foundation
import Observation

/// Source of truth for the newest release found and whether this app may install it.
@MainActor
@Observable
final class UpdateRepository {
    /// Set by a check that found a release newer than this app; cleared by one that did not.
    private(set) var available: AvailableUpdate?
    private(set) var lastChecked: Date?
    let source: InstallSource

    private let releases: ReleaseService
    private let installer: UpdateInstaller
    private let app: URL
    private let now: () -> Date

    init(
        releases: ReleaseService, installer: UpdateInstaller, source: InstallSource,
        app: URL = Bundle.main.bundleURL, now: @escaping () -> Date = Date.init
    ) {
        self.releases = releases
        self.installer = installer
        self.source = source
        self.app = app
        self.now = now
    }

    var current: AppVersion { releases.current }

    /// A failed check keeps what was found before: no answer is not "up to date".
    func check() async -> Result<AvailableUpdate?, UpdateError> {
        let result = await releases.newerRelease()
        if case let .success(update) = result {
            available = update
            lastChecked = now()
        }
        return result
    }

    /// Success means the swap is waiting for Cleat to quit; the caller quits.
    func install() async -> Result<Void, UpdateError> {
        guard source == .direct else { return .failure(.ownedByHomebrew) }
        guard let update = available else { return .failure(.nothingToInstall) }
        return await installer.install(update, replacing: app)
    }
}
