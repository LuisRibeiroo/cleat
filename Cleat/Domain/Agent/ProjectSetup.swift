import Foundation

/// A file the agents of a project read for context.
struct ContextFile: Equatable, Sendable {
    /// Relative to the project's folder.
    var path: String
    /// `nil` when the file does not exist yet.
    var contents: String?
    /// Other names that are links to this file.
    var aliases: [String] = []

    var names: [String] { [path] + aliases }
}

/// What a project already has for its agents.
struct ProjectScan: Equatable, Sendable {
    var root: String
    /// Existing files and rules folders, links counted once, the most common first.
    var files: [ContextFile] = []
    /// `CLEAT.md`, when it exists.
    var separate: ContextFile?
    /// Names that are taken and left alone, such as a link out of the project.
    var occupied: [String] = []
    var notes: [String] = []
}

/// Where the guide goes: its own `CLEAT.md`, or inside one of the context files.
enum SetupLayout: Equatable, Sendable {
    case separate
    case inline(String)

    var name: String { self == .separate ? "separate" : "inline" }
}

struct SetupError: Error, Equatable {
    var message: String
}

struct FileChange: Equatable, Sendable {
    enum Action: String, Sendable { case created, updated, linked, kept }

    var path: String
    var action: Action
    /// The whole new text, for `created` and `updated`.
    var contents: String?
    /// The file a new link points at, for `linked`.
    var linkTo: String?
}

/// The rules of `cleat init`: what a project has, and what has to change. It never removes text;
/// only what is between Cleat's markers is ever replaced, and only when asked to update.
enum ProjectSetup {
    static let separateName = "CLEAT.md"
    /// In the order they are preferred for the guide.
    static let contextNames = [
        "AGENTS.md", "CLAUDE.md", ".claude/CLAUDE.md", "GEMINI.md", ".github/copilot-instructions.md",
        ".cursorrules", ".windsurfrules", ".clinerules",
    ]
    static let primaryName = "AGENTS.md"

    /// The layout the project already has, so it is not asked again.
    static func layout(of scan: ProjectScan) throws(SetupError) -> SetupLayout? {
        if scan.separate != nil { return .separate }
        for file in scan.files {
            if let body = try block(of: file), body.contains(CleatGuide.signature) { return .inline(file.path) }
        }
        return nil
    }

    /// The `cleat` commands the guide does not mention yet. Empty when there is no guide.
    static func missingCommands(_ scan: ProjectScan) throws(SetupError) -> [String] {
        let text: String
        switch try layout(of: scan) {
        case .separate:
            guard let file = scan.separate, let body = try block(of: file) else { return [] }
            text = body
        case let .inline(path):
            guard let file = scan.files.first(where: { $0.path == path }), let body = try block(of: file) else { return [] }
            text = body
        case nil: return []
        }
        return CleatGuide.commands.filter { !text.contains("cleat \($0)") }
    }

    /// Markers, links and commands are all in place.
    static func isConfigured(_ scan: ProjectScan) throws(SetupError) -> Bool {
        guard let layout = try layout(of: scan), try missingCommands(scan).isEmpty else { return false }
        for file in scan.files where layout != .inline(file.path) {
            if try block(of: file) == nil { return false }
        }
        return true
    }

    /// The context file a name points at, ignoring case. The first one when no name is given.
    static func target(_ name: String?, in scan: ProjectScan) throws(SetupError) -> String {
        guard let name else { return scan.files.first?.path ?? primaryName }
        let match = scan.files.first { $0.names.contains { $0.caseInsensitiveCompare(name) == .orderedSame } }
        if let match { return match.path }
        let known = scan.files.map(\.path).joined(separator: ", ")
        throw SetupError(message: "No context file is named \(name). Found: \(known.isEmpty ? "none" : known).")
    }

    static func changes(_ scan: ProjectScan, layout: SetupLayout, update: Bool) throws(SetupError) -> [FileChange] {
        var files = scan.files
        var links: [FileChange] = []
        if files.isEmpty {
            guard !scan.occupied.contains(primaryName) else {
                throw SetupError(message: "\(primaryName) is a link Cleat does not follow. Add a context file in the project first.")
            }
            files = [ContextFile(path: primaryName, contents: nil)]
            if !scan.occupied.contains("CLAUDE.md") {
                links = [FileChange(path: "CLAUDE.md", action: .linked, linkTo: primaryName)]
            }
        }
        let guidePath: String
        var changes: [FileChange] = []
        switch layout {
        case .separate:
            guidePath = separateName
            changes.append(try separateChange(scan.separate, update: update))
        case let .inline(path):
            guidePath = files.contains { $0.path == path } ? path : files[0].path
        }
        for file in files {
            let isGuide = file.path == guidePath
            let body = isGuide ? CleatGuide.guide : CleatGuide.rule(link: relativeLink(from: file.path, to: guidePath))
            changes.append(try change(file, body: body, isGuide: isGuide, update: update))
        }
        return changes + links
    }

    /// `CLEAT.md` is written once. One without markers is someone's own, and stays as it is.
    private static func separateChange(_ file: ContextFile?, update: Bool) throws(SetupError) -> FileChange {
        guard let file, let contents = file.contents else {
            return FileChange(path: separateName, action: .created, contents: MarkedBlock.wrap(CleatGuide.guide) + "\n")
        }
        guard update, try block(of: file) != nil else { return FileChange(path: file.path, action: .kept) }
        return try replacing(file.path, contents, body: CleatGuide.guide)
    }

    private static func change(_ file: ContextFile, body: String, isGuide: Bool, update: Bool) throws(SetupError) -> FileChange {
        guard let contents = file.contents else {
            let text = frontMatter(for: file.path) + MarkedBlock.wrap(body) + "\n"
            return FileChange(path: file.path, action: .created, contents: text)
        }
        guard let existing = try block(of: file) else {
            return FileChange(path: file.path, action: .updated, contents: MarkedBlock.appending(body, to: contents))
        }
        // The chosen file may still hold only the short rule, which the guide takes the place of.
        let lacksGuide = isGuide && !existing.contains(CleatGuide.signature)
        guard update || lacksGuide else { return FileChange(path: file.path, action: .kept) }
        return try replacing(file.path, contents, body: body)
    }

    private static func replacing(_ path: String, _ contents: String, body: String) throws(SetupError) -> FileChange {
        let text = try MarkedBlock.replacing(body, in: contents, file: path)
        return text == contents ? FileChange(path: path, action: .kept) : FileChange(path: path, action: .updated, contents: text)
    }

    static func block(of file: ContextFile) throws(SetupError) -> String? {
        guard let contents = file.contents else { return nil }
        return try MarkedBlock.body(in: contents, file: file.path)
    }

    /// Cursor reads a rule on every request only when its front matter says so.
    private static func frontMatter(for path: String) -> String {
        guard path.hasSuffix(".mdc") else { return "" }
        return "---\ndescription: Run apps and read logs with Cleat\nalwaysApply: true\n---\n"
    }

    static func relativeLink(from file: String, to target: String) -> String {
        let folders = file.split(separator: "/").dropLast()
        var rest = target.split(separator: "/")[...]
        var shared = 0
        for folder in folders {
            guard rest.count > 1, rest.first == folder else { break }
            rest = rest.dropFirst()
            shared += 1
        }
        let up = String(repeating: "../", count: folders.count - shared)
        return up + rest.joined(separator: "/")
    }
}
