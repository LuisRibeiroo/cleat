import Foundation

/// Opens the Cleat this command belongs to, in the background and in the menu bar only: the
/// window opens only on a first launch.
enum AppLauncher {
    static func launch() throws(ConnectionError) {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/open")
        process.arguments = ["-g"] + (ownBundle().map { [$0.path(percentEncoded: false)] } ?? ["-a", "Cleat"])
        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            throw .launchFailed(error.localizedDescription)
        }
    }

    /// The `.app` that holds this command, once symbolic links are followed; nil when it is not in one.
    private static func ownBundle() -> URL? {
        let executable = URL(filePath: Bundle.main.executablePath ?? CommandLine.arguments[0]).resolvingSymlinksInPath()
        var folder = executable
        while folder.path != "/" {
            if folder.pathExtension == "app" { return folder }
            folder.deleteLastPathComponent()
        }
        return nil
    }
}
