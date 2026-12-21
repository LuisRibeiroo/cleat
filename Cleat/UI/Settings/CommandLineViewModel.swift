import Observation

/// Settings › Command line: the state of the `cleat` link and the button that makes it.
@MainActor
@Observable
final class CommandLineViewModel {
    private(set) var status: CommandLineStatus
    private(set) var error: String?

    private let installer: CommandLineInstaller
    private let searchPath: () async -> String?
    private let linkSkill: () async -> Void

    init(
        installer: CommandLineInstaller, searchPath: @escaping () async -> String?,
        linkSkill: @escaping () async -> Void = {}
    ) {
        self.installer = installer
        self.searchPath = searchPath
        self.linkSkill = linkSkill
        status = installer.status(searchPath: nil)
    }

    /// Reads the link again, and the `PATH` of a login shell.
    func refresh() async {
        status = installer.status(searchPath: await searchPath())
    }

    func install() async {
        switch installer.install() {
        case .success:
            error = nil
            await linkSkill()
        case let .failure(failure): error = failure.localizedDescription
        }
        await refresh()
    }
}
