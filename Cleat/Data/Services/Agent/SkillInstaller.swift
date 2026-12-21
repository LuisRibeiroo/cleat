import Foundation

/// Links the `cleat` skill that ships in the app into Claude Code's folder. A skill that is
/// already there and is not this app's is the user's, and is left alone.
struct SkillInstaller {
    let source: URL
    let home: URL

    static func standard() -> SkillInstaller {
        SkillInstaller(
            source: Bundle.main.bundleURL.appending(path: "Contents/Resources/skills/cleat"),
            home: URL(filePath: NSHomeDirectory()))
    }

    /// `CLAUDE_CONFIG_DIR` of the login shell, else `~/.claude`.
    func configFolder(environment: [String: String]) -> URL {
        if let folder = environment["CLAUDE_CONFIG_DIR"]?.trimmed, !folder.isEmpty { return URL(filePath: folder) }
        return home.appending(path: ".claude")
    }

    func isInstalled(in folder: URL) -> Bool {
        exists(folder.appending(path: "skills/cleat/SKILL.md"))
    }

    /// Returns whether the skill is there afterwards. Does nothing where Claude Code is not used.
    @discardableResult
    func install(in folder: URL) -> Bool {
        let manager = FileManager.default
        let link = folder.appending(path: "skills/cleat")
        let path = link.path(percentEncoded: false)
        guard exists(folder), exists(source.appending(path: "SKILL.md")) else { return isInstalled(in: folder) }
        do {
            if let destination = try? manager.destinationOfSymbolicLink(atPath: path) {
                // An older copy of Cleat, or a link to nothing, is repointed.
                guard destination.contains("/Cleat.app/") || !isInstalled(in: folder) else { return true }
                try manager.removeItem(atPath: path)
            } else if exists(link) {
                return isInstalled(in: folder)
            }
            try manager.createDirectory(at: link.deletingLastPathComponent(), withIntermediateDirectories: true)
            try manager.createSymbolicLink(at: link, withDestinationURL: source)
        } catch {
            return isInstalled(in: folder)
        }
        return isInstalled(in: folder)
    }

    private func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
    }
}
