import Foundation

/// Reads and writes the context files of a project. A link is followed and stays a link; one that
/// leaves the project is left alone, since other projects may share its file.
struct ContextFileStore {
    private let manager = FileManager.default
    private static let ruleFolders = [(folder: ".cursor/rules", file: "cleat.mdc"), (folder: ".clinerules", file: "cleat.md")]

    /// The nearest folder with a `.git`, else the folder itself. Never the home folder or `/`.
    func root(for path: String) -> Result<String, SetupError> {
        var folder = URL(filePath: path).standardizedFileURL
        var isFolder: ObjCBool = false
        guard manager.fileExists(atPath: folder.path(percentEncoded: false), isDirectory: &isFolder), isFolder.boolValue else {
            return .failure(SetupError(message: "\(path) is not a folder."))
        }
        let start = folder
        while folder.pathComponents.count > 1, !exists(folder.appending(path: ".git")) {
            folder.deleteLastPathComponent()
        }
        let found = folder.pathComponents.count > 1 ? folder : start
        let text = Self.trimmed(found.path(percentEncoded: false))
        guard text != "/", text != Self.trimmed(NSHomeDirectory()) else {
            return .failure(SetupError(message: "\(text) is not a project folder. Run `cleat init` inside the project."))
        }
        return .success(text)
    }

    func scan(root: String) -> Result<ProjectScan, SetupError> {
        var scan = ProjectScan(root: root)
        do {
            var found: [(name: String, resolved: URL, isLink: Bool)] = []
            for name in ProjectSetup.contextNames + [ProjectSetup.separateName] {
                if let entry = entry(name, root: root, scan: &scan) { found.append(entry) }
            }
            // The real file first, so a link to it becomes its alias and not the other way round.
            for entry in found.filter({ !$0.isLink }) + found.filter(\.isLink) {
                try add(entry, to: &scan)
            }
            scan.files.sort { priority($0.path) < priority($1.path) }
            try addRuleFolders(to: &scan)
        } catch {
            return .failure(SetupError(message: "Could not read the context files: \(error.localizedDescription)"))
        }
        return .success(scan)
    }

    func apply(_ changes: [FileChange], root: String) -> Result<Void, SetupError> {
        let base = URL(filePath: root)
        for change in changes where change.action != .kept {
            let file = base.appending(path: change.path)
            do {
                try manager.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                if let target = change.linkTo {
                    try manager.createSymbolicLink(atPath: file.path(percentEncoded: false), withDestinationPath: target)
                } else if let contents = change.contents {
                    try contents.write(to: file.resolvingSymlinksInPath(), atomically: true, encoding: .utf8)
                }
            } catch {
                return .failure(SetupError(message: "Could not write \(change.path): \(error.localizedDescription)"))
            }
        }
        return .success(())
    }

    /// The file or link at `name`, whatever the case of the name on disk.
    private func entry(_ name: String, root: String, scan: inout ProjectScan) -> (name: String, resolved: URL, isLink: Bool)? {
        guard let actual = actualName(name, root: root) else { return nil }
        let file = URL(filePath: root).appending(path: actual)
        let isLink = (try? manager.destinationOfSymbolicLink(atPath: file.path(percentEncoded: false))) != nil
        var isFolder: ObjCBool = false
        let resolved = file.resolvingSymlinksInPath()
        let isThere = manager.fileExists(atPath: resolved.path(percentEncoded: false), isDirectory: &isFolder)
        // A rules folder is read on its own.
        if isThere, isFolder.boolValue { return nil }
        let inside = Self.trimmed(URL(filePath: root).resolvingSymlinksInPath().path(percentEncoded: false)) + "/"
        guard isThere, resolved.path(percentEncoded: false).hasPrefix(inside) else {
            scan.occupied.append(name)
            scan.notes.append("\(actual) is a link to a file outside this project, or to nothing: left as it is.")
            return nil
        }
        return (actual, resolved, isLink)
    }

    private func add(_ entry: (name: String, resolved: URL, isLink: Bool), to scan: inout ProjectScan) throws {
        let contents = try String(contentsOf: entry.resolved, encoding: .utf8)
        if entry.name.caseInsensitiveCompare(ProjectSetup.separateName) == .orderedSame {
            scan.separate = ContextFile(path: entry.name, contents: contents)
            return
        }
        let root = URL(filePath: scan.root)
        let same = scan.files.firstIndex { root.appending(path: $0.path).resolvingSymlinksInPath() == entry.resolved }
        if let same {
            scan.files[same].aliases.append(entry.name)
        } else {
            scan.files.append(ContextFile(path: entry.name, contents: contents))
        }
    }

    private func addRuleFolders(to scan: inout ProjectScan) throws {
        for rules in Self.ruleFolders {
            let folder = URL(filePath: scan.root).appending(path: rules.folder)
            var isFolder: ObjCBool = false
            guard manager.fileExists(atPath: folder.path(percentEncoded: false), isDirectory: &isFolder),
                  isFolder.boolValue else { continue }
            let file = folder.appending(path: rules.file)
            let contents = exists(file) ? try String(contentsOf: file, encoding: .utf8) : nil
            scan.files.append(ContextFile(path: "\(rules.folder)/\(rules.file)", contents: contents))
        }
    }

    private func actualName(_ name: String, root: String) -> String? {
        var folder = URL(filePath: root)
        var found: [String] = []
        for part in name.split(separator: "/") {
            let entries = (try? manager.contentsOfDirectory(atPath: folder.path(percentEncoded: false))) ?? []
            guard let match = entries.first(where: { $0 == part })
                ?? entries.first(where: { $0.caseInsensitiveCompare(part) == .orderedSame }) else { return nil }
            found.append(match)
            folder.append(path: match)
        }
        return found.joined(separator: "/")
    }

    private func priority(_ path: String) -> Int {
        ProjectSetup.contextNames.firstIndex { $0.caseInsensitiveCompare(path) == .orderedSame } ?? Int.max
    }

    private func exists(_ url: URL) -> Bool {
        manager.fileExists(atPath: url.path(percentEncoded: false))
    }

    private static func trimmed(_ path: String) -> String {
        path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
    }
}
