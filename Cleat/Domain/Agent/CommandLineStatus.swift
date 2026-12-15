import Foundation

/// Where the `cleat` command stands on this Mac, for Settings.
struct CommandLineStatus: Equatable {
    enum Link: Equatable {
        case notInstalled
        /// The link points at the command inside this app.
        case installed
        /// A link to another copy of the command, such as an older build. Install repoints it.
        case pointsElsewhere(String)
        /// A file that is not a link is in the way. It is never overwritten.
        case blocked
    }

    var link: Link
    /// The folder of the link is in the `PATH` of a login shell.
    var isOnPath: Bool
    var helperPath: String
    var linkPath: String

    var canInstall: Bool {
        switch link {
        case .notInstalled, .pointsElsewhere: true
        case .installed, .blocked: false
        }
    }

    var buttonTitle: String {
        if case .pointsElsewhere = link { return "Update link" }
        return "Install"
    }

    var summary: String {
        switch link {
        case .notInstalled: "Not installed. Agents can still call the full path below."
        case .installed: isOnPath ? "Installed. Agents can run `cleat`." : "Installed, but its folder is not on your PATH."
        case let .pointsElsewhere(path): "The link points at another copy: \(path)"
        case .blocked: "A file that is not a link is at \(linkPath). Move it, then install."
        }
    }

    /// The line that puts the folder on the `PATH`, when it is not there.
    var pathAdvice: String? {
        guard link == .installed, !isOnPath else { return nil }
        return #"export PATH="$HOME/.local/bin:$PATH""#
    }
}
