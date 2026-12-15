import Foundation

/// Finds the Project a command is about: named by `--project`, or the one whose folder holds the
/// working folder. When it cannot, the error lists the choices.
enum ProjectMatcher {
    static func resolve(_ projects: [Project], query: String?, workingFolder: String?) -> Result<Project, AgentError> {
        if let query { return byQuery(projects, query: query) }
        if let workingFolder, let inside = containing(projects, folder: workingFolder) { return .success(inside) }
        let options = list(projects)
        return .failure(.usage(
            "No Project chosen, and the working folder is in none. Pass --project. \(options)", next: "cleat projects"))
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

    /// The deepest Project whose folder contains `folder`.
    static func containing(_ projects: [Project], folder: String) -> Project? {
        let folder = standardized(folder)
        return projects
            .filter { folder == $0.path || folder.hasPrefix($0.path + "/") }
            .max { $0.path.count < $1.path.count }
    }

    private static func list(_ projects: [Project]) -> String {
        projects.isEmpty ? "No Project is added yet." : "Projects: " + projects.map(\.name).joined(separator: ", ") + "."
    }

    private static func standardized(_ path: String) -> String {
        URL(filePath: path).standardizedFileURL.path(percentEncoded: false).trimmingSuffix("/")
    }
}
