import Foundation

/// A release newer than the running app, with what installing it needs.
struct AvailableUpdate: Equatable, Sendable {
    let version: AppVersion
    /// The release page, for the notes.
    let page: URL
    let archive: URL
    let checksum: URL
}

/// Who installed the running app, and so who may replace it (ADR-0010).
enum InstallSource: Equatable, Sendable {
    case direct
    /// A Homebrew cask owns `Cleat.app`: only `brew` updates it.
    case homebrew

    static let homebrewCommand = "brew upgrade --cask cleat"
}

/// Why an update could not be checked or installed.
enum UpdateError: LocalizedError, Equatable, Sendable {
    case offline(String)
    case unreadableRelease
    case missingAssets
    case checksumMismatch
    case invalidApp(String)
    case notWritable(String)
    case unpackFailed(String)
    case nothingToInstall
    case ownedByHomebrew

    var errorDescription: String? {
        switch self {
        case let .offline(reason): "Could not reach GitHub: \(reason)"
        case .unreadableRelease: "GitHub answered with a release Cleat cannot read."
        case .missingAssets: "The latest release has no Cleat.zip with its checksum."
        case .checksumMismatch: "The download does not match its checksum, so it was not installed."
        case let .invalidApp(reason): "The download is not a valid Cleat: \(reason)"
        case let .notWritable(folder): "Cleat cannot replace itself in \(folder). Update with the curl line in the README."
        case let .unpackFailed(reason): "Could not unpack the update: \(reason)"
        case .nothingToInstall: "There is no update to install."
        case .ownedByHomebrew: "Homebrew owns this install. Run \(InstallSource.homebrewCommand)."
        }
    }
}
