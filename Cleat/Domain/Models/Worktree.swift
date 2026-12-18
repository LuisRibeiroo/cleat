import Foundation

/// One checkout of a Project's repository, as git lists it (see CONTEXT.md).
struct Worktree: Identifiable, Hashable, Sendable {
    var path: String
    var head = ""
    /// The short name of the branch checked out. `nil` when detached, or bare.
    var branch: String?
    var isDetached = false
    var isBare = false
    var isLocked = false
    /// Git recorded it, but its folder is gone.
    var isPrunable = false

    var id: String { path }

    /// What to call it: the branch, else the commit it sits on, else its folder.
    var name: String {
        if let branch { return branch }
        if isDetached, !head.isEmpty { return "detached \(head.prefix(7))" }
        return (path as NSString).lastPathComponent
    }

    /// The same folder, whatever symbolic links or trailing slash the path went through.
    static func normalized(_ path: String) -> String {
        URL(filePath: path).resolvingSymlinksInPath().standardizedFileURL.path(percentEncoded: false)
            .trimmingSuffix("/")
    }
}

// MARK: Parsing

extension Worktree {
    /// Reads `git worktree list --porcelain`: one block per worktree, `worktree <path>` first, the
    /// blocks apart by an empty line. Keys it does not know are skipped, so a newer git still reads.
    static func parse(_ porcelain: String) -> [Worktree] {
        var found: [Worktree] = []
        var current: Worktree?
        // `lines` also splits `\r\n`, which Swift reads as one character, not as `\n`.
        for line in porcelain.lines {
            if line.isEmpty {
                if let finished = current { found.append(finished) }
                current = nil
                continue
            }
            let (key, value) = Self.split(line)
            if key == "worktree" {
                if let finished = current { found.append(finished) }
                current = value.isEmpty ? nil : Worktree(path: value)
            } else if current != nil {
                current?.read(key: key, value: value)
            }
        }
        if let finished = current { found.append(finished) }
        return found
    }

    private mutating func read(key: String, value: String) {
        switch key {
        case "HEAD": head = value
        case "branch": branch = Self.shortName(of: value)
        case "detached": isDetached = true
        case "bare": isBare = true
        case "locked": isLocked = true
        case "prunable": isPrunable = true
        default: break
        }
    }

    private static func split(_ line: String) -> (key: String, value: String) {
        guard let space = line.firstIndex(of: " ") else { return (line, "") }
        return (String(line[..<space]), String(line[line.index(after: space)...]))
    }

    /// `refs/heads/feature/x` is `feature/x`.
    private static func shortName(of reference: String) -> String? {
        let name = reference.hasPrefix("refs/heads/") ? String(reference.dropFirst("refs/heads/".count))
            : reference.hasPrefix("refs/") ? String(reference.dropFirst("refs/".count)) : reference
        return name.isEmpty ? nil : name
    }
}

// MARK: Of a Project

extension Worktree {
    /// The worktrees as they apply to a Project folder. A Project may be a folder inside the
    /// repository, so each worktree is given as the same folder inside it. Those that cannot run
    /// (bare, gone, or without that folder) are left out. Empty when the folder is in none of them.
    static func runnable(
        _ all: [Worktree], forFolder folder: String, exists: (String) -> Bool = { FileManager.default.fileExists(atPath: $0) }
    ) -> [Worktree] {
        let wanted = normalized(folder)
        let owners = all.filter { !$0.isBare && (wanted == normalized($0.path) || wanted.hasPrefix(normalized($0.path) + "/")) }
        guard let owner = owners.max(by: { normalized($0.path).count < normalized($1.path).count }) else { return [] }
        let inside = String(wanted.dropFirst(normalized(owner.path).count))
        return all.compactMap { worktree -> Worktree? in
            guard !worktree.isBare, !worktree.isPrunable else { return nil }
            var moved = worktree
            moved.path = worktree.path.trimmingSuffix("/") + inside
            return exists(moved.path) ? moved : nil
        }
    }
}
