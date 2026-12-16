import Foundation

/// Tells whether a Homebrew cask owns this copy of Cleat, as `scripts/install.sh` does.
struct InstallSourceDetector: Sendable {
    /// Where Homebrew keeps the casks it installed, on Apple silicon and on Intel.
    static let caskrooms = ["/opt/homebrew/Caskroom/cleat", "/usr/local/Caskroom/cleat"]

    var fileSystem = FileSystem.real

    func detect() -> InstallSource {
        Self.caskrooms.contains(where: fileSystem.isDirectory) ? .homebrew : .direct
    }
}
