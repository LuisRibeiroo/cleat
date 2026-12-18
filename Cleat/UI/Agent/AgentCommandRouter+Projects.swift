import Foundation

extension AgentCommandRouter {
    func projectsList() -> AgentResult {
        .data(["projects": .array(sources.projectRepository.projects.map(Self.json))])
    }

    /// Adds the folder, or answers with the Project already there (`added` says which).
    func projectsAdd(_ args: AgentArguments) -> AgentResult {
        guard let path = args.string("path") else {
            return .error(.usage("Say which folder to add.", next: "cleat projects add <folder>"))
        }
        let folder = Self.absolute(path, relativeTo: args.workingFolder)
        let known = sources.projectRepository.projects.map(\.id)
        switch sources.projectRepository.add(path: folder) {
        case let .failure(error):
            return .error(.usage(error.message, next: "cleat projects add <folder>"))
        case let .success(project):
            sources.projects.add(path: project.path)
            let added = !known.contains(project.id)
            let current = sources.projectRepository.project(project.id) ?? project
            return .data(["project": Self.json(current), "added": .bool(added)])
        }
    }

    func configsList(_ args: AgentArguments) async -> AgentResult {
        switch await project(args) {
        case let .failure(error):
            return .error(error)
        case let .success(project):
            let complete = await sources.projects.prepare(project)
            let configs = sources.projects.configurations(for: project)
            var notes: [JSONValue] = []
            if !complete { notes.append(.string(Self.incompleteNote)) }
            return .data([
                "project": Self.json(project), "configs": .array(configs.map(Self.json)), "complete": .bool(complete),
                "problems": .array(sources.projects.detectionProblems(for: project.id).map { .string($0) }),
                "notes": .array(notes),
            ])
        }
    }

    /// Xcode schemes and Gradle variants come from slow tools; the list is what is known so far.
    static let incompleteNote = "Xcode schemes or Gradle variants are still being detected, so this list may be missing Run Configurations. Run `cleat configs` again in a minute."

    static func json(_ project: Project) -> JSONValue {
        [
            "id": .string(project.id.uuidString), "name": .string(project.name), "path": .string(project.path),
            "stacks": .array(project.stacks.map { .string($0.rawValue) }),
            "worktree": project.checkout.map { ["branch": .string($0.name), "path": .string($0.path)] } ?? .null,
        ]
    }

    static func json(_ configuration: RunConfiguration) -> JSONValue {
        var mode = JSONValue.null
        if case let .flutter(launch) = configuration.kind { mode = .string(launch.effectiveMode.rawValue) }
        return [
            "id": .string(configuration.id), "name": .string(configuration.name),
            "source": .string(configuration.source.agentName), "stack": JSONValue(configuration.source.stack?.rawValue),
            "kind": .string(configuration.kind.agentName), "mode": mode,
            "needsDevice": .bool(configuration.needsDevice), "runnable": .bool(configuration.unavailableReason == nil),
            "unavailableReason": JSONValue(configuration.unavailableReason),
        ]
    }

    private static func absolute(_ path: String, relativeTo folder: String?) -> String {
        let expanded = (path as NSString).expandingTildeInPath
        if expanded.hasPrefix("/") { return expanded }
        return URL(filePath: folder ?? FileManager.default.currentDirectoryPath).appending(path: expanded).path(percentEncoded: false)
    }
}

extension RunConfiguration.Source {
    var agentName: String {
        switch self {
        case .stack: "stack"
        case .tasks: "tasks"
        case .launch: "launch"
        }
    }

    var stack: Stack? { if case let .stack(stack) = self { stack } else { nil } }
}

extension RunConfiguration.Kind {
    var agentName: String {
        switch self {
        case .flutter: "flutter"
        case .android: "android"
        case .ios: "ios"
        case .command: "command"
        case .tasksOnly: "tasksOnly"
        }
    }
}
