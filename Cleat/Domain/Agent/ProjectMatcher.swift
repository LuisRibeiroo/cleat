import Foundation

/// Finds the Project a command is about: named by `--project`, or the one whose folder holds the
/// working folder, or whose worktree does. `--worktree` says which worktree of it to run from.
/// When it cannot, the error lists the choices.
enum ProjectMatcher {
    /// The worktrees of each Project, as `Worktree.runnable` gives them. Left out, a Project has only
    /// the folder that was added.
    typealias Worktrees = [Project.ID: [Worktree]]

    static func resolve(
        _ projects: [Project], query: String?, workingFolder: String?, worktree: String? = nil,
        worktrees: Worktrees = [:]
    ) -> Result<Project, AgentError> {
        let found: Result<(project: Project, inside: Worktree?), AgentError>
        if let query {
            found = byQuery(projects, query: query).map { ($0, nil) }
        } else if let workingFolder, let inside = containing(projects, folder: workingFolder, worktrees: worktrees) {
            found = .success(inside)
        } else {
            let options = list(projects)
            return .failure(.usage(
                "No Project chosen, and the working folder is in none. Pass --project. \(options)", next: "cleat projects"))
        }
        return found.flatMap { choose(worktree, project: $0.project, inside: $0.inside, worktrees: worktrees) }
    }

    /// The worktree asked for, else the one the working folder is in, else the folder that was added.
    private static func choose(
        _ query: String?, project: Project, inside: Worktree?, worktrees: Worktrees
    ) -> Result<Project, AgentError> {
        let all = worktrees[project.id] ?? []
        if let query {
            return worktree(query, of: project, in: all).map(project.using)
        }
        let own = all.first { Worktree.normalized($0.path) == Worktree.normalized(project.path) }
        return .success(project.using(inside ?? own))
    }

    /// A branch (ignoring case), a folder name, or a folder that names exactly one worktree.
    static func worktree(_ query: String, of project: Project, in all: [Worktree]) -> Result<Worktree, AgentError> {
        let wanted = query.trimmingCharacters(in: .whitespaces)
        let folder = Worktree.normalized(wanted)
        let matches = { (test: (Worktree) -> Bool) in all.filter(test) }
        let exact = matches { Worktree.normalized($0.path) == folder }
        if let only = exact.first, exact.count == 1 { return .success(only) }
        let named = matches {
            $0.name.caseInsensitiveCompare(wanted) == .orderedSame
                || ($0.path as NSString).lastPathComponent.caseInsensitiveCompare(wanted) == .orderedSame
        }
        if let only = named.first, named.count == 1 { return .success(only) }
        let reason = named.isEmpty
            ? "“\(project.name)” has no worktree “\(wanted)”."
            : "More than one worktree of “\(project.name)” is called “\(wanted)”: pass its folder."
        let options = (named.isEmpty ? all : named).map(\.name)
        let choices = options.isEmpty ? "It has only its own folder." : "Worktrees: " + options.joined(separator: ", ") + "."
        return .failure(.usage("\(reason) \(choices)", next: "cleat configs --project \(project.name)"))
    }

    /// An id, a folder, or a name (ignoring case) that names exactly one Project.
    private static func byQuery(_ projects: [Project], query: String) -> Result<Project, AgentError> {
        let wanted = query.trimmingCharacters(in: .whitespaces)
        let folder = standardized(wanted)
        let exact = projects.filter { $0.id.uuidString.caseInsensitiveCompare(wanted) == .orderedSame || $0.path == folder }
        if let only = exact.first, exact.count == 1 { return .success(only) }
        let named = projects.filter { $0.name.caseInsensitiveCompare(wanted) == .orderedSame }
        if named.count == 1, let only = named.first { return .success(only) }
        let reason = named.isEmpty ? "No Project matches “\(wanted)”." : "More than one Project is named “\(wanted)”: pass its id or folder."
        return .failure(.usage("\(reason) \(list(named.isEmpty ? projects : named))", next: "cleat projects"))
    }

    /// The deepest Project folder or worktree that contains `folder`, with the worktree when that is
    /// what it is in. A worktree inside a Project's folder is found before the Project.
    static func containing(
        _ projects: [Project], folder: String, worktrees: Worktrees
    ) -> (project: Project, inside: Worktree?)? {
        let folder = Worktree.normalized(folder)
        // Git gives real paths and a shell may give a link to them, so both are resolved.
        let places = projects.flatMap { project in
            [(project: project, inside: Worktree?.none, path: Worktree.normalized(project.path))]
                + (worktrees[project.id] ?? []).map { (project: project, inside: Optional($0), path: Worktree.normalized($0.path)) }
        }
        let best = places
            .filter { folder == $0.path || folder.hasPrefix($0.path + "/") }
            .max { $0.path.count < $1.path.count }
        return best.map { ($0.project, $0.inside) }
    }

    /// The deepest Project whose folder contains `folder`.
    static func containing(_ projects: [Project], folder: String) -> Project? {
        containing(projects, folder: folder, worktrees: [:])?.project
    }

    private static func list(_ projects: [Project]) -> String {
        projects.isEmpty ? "No Project is added yet." : "Projects: " + projects.map(\.name).joined(separator: ", ") + "."
    }

    private static func standardized(_ path: String) -> String {
        URL(filePath: path).standardizedFileURL.path(percentEncoded: false).trimmingSuffix("/")
    }
}
