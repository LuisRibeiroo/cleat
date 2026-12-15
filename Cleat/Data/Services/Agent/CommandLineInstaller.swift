import Foundation

enum CommandLineError: Error, Equatable, LocalizedError {
    case helperMissing(String)
    case blocked(String)
    case failed(String)

    var errorDescription: String? {
        switch self {
        case let .helperMissing(path): "The command is not in this app: \(path) is missing. Build the app again."
        case let .blocked(path): "A file that is not a link is at \(path). Move it first."
        case let .failed(message): "Could not link the command: \(message)"
        }
    }
}

/// Links the `cleat` command of this app into a folder on the user's PATH. A link needs no
/// administrator password, and it follows the app when the app is rebuilt in the same place.
struct CommandLineInstaller {
    let helper: URL
    let folder: URL

    /// `~/.local/bin`, and the command that lives inside the running app.
    static func standard() -> CommandLineInstaller {
        CommandLineInstaller(
            helper: Bundle.main.bundleURL.appending(path: "Contents/Helpers/cleat"),
            folder: URL(filePath: NSHomeDirectory()).appending(path: ".local/bin"))
    }

    var link: URL { folder.appending(path: "cleat") }

    func status(searchPath: String?) -> CommandLineStatus {
        CommandLineStatus(
            link: currentLink(), isOnPath: Self.contains(folder.path(percentEncoded: false), in: searchPath),
            helperPath: helper.path(percentEncoded: false), linkPath: link.path(percentEncoded: false))
    }

    func install() -> Result<Void, CommandLineError> {
        let manager = FileManager.default
        guard manager.fileExists(atPath: helper.path(percentEncoded: false)) else {
            return .failure(.helperMissing(helper.path(percentEncoded: false)))
        }
        if currentLink() == .blocked { return .failure(.blocked(link.path(percentEncoded: false))) }
        do {
            try manager.createDirectory(at: folder, withIntermediateDirectories: true)
            if (try? manager.destinationOfSymbolicLink(atPath: link.path(percentEncoded: false))) != nil {
                try manager.removeItem(at: link)
            }
            try manager.createSymbolicLink(at: link, withDestinationURL: helper)
            return .success(())
        } catch {
            return .failure(.failed(error.localizedDescription))
        }
    }

    private func currentLink() -> CommandLineStatus.Link {
        let manager = FileManager.default
        let path = link.path(percentEncoded: false)
        if let destination = try? manager.destinationOfSymbolicLink(atPath: path) {
            return destination == helper.path(percentEncoded: false) ? .installed : .pointsElsewhere(destination)
        }
        // `fileExists` follows links, so a file that is not a link is told apart here.
        return (try? manager.attributesOfItem(atPath: path)) == nil ? .notInstalled : .blocked
    }

    static func contains(_ folder: String, in searchPath: String?) -> Bool {
        (searchPath ?? "").split(separator: ":").contains { String($0) == folder }
    }
}
