import Foundation

/// `cleat init`. Inspecting only reads; the command line applies only for a person at a terminal,
/// never inside an LLM agent.
extension AgentCommandRouter {
    private struct Setup {
        var scan: ProjectScan
        var layout: SetupLayout?
    }

    private func setup(_ args: AgentArguments) -> Result<Setup, SetupError> {
        let store = ContextFileStore()
        let folder = args.string("path").map { Self.absolute($0, relativeTo: args.workingFolder) }
            ?? args.workingFolder ?? ""
        return store.root(for: folder).flatMap(store.scan).flatMap { scan in
            Result { () throws(SetupError) in Setup(scan: scan, layout: try ProjectSetup.layout(of: scan)) }
        }
    }

    func initInspect(_ args: AgentArguments) -> AgentResult {
        do {
            let setup = try setup(args).get()
            let scan = setup.scan
            let runLines = RunLines.find(in: scan.files)
            let update = args.bool("update")
            let configured = try ProjectSetup.isConfigured(scan)
            let instructions = SetupInstructions.text(
                scan: scan, layout: setup.layout, runLines: runLines, isProject: isProject(scan.root), update: update)
            return .data([
                "root": .string(scan.root), "configured": .bool(configured),
                "layout": JSONValue(setup.layout?.name),
                "files": .array(scan.files.map(Self.json)), "runLines": .array(runLines.map(Self.json)),
                "missingCommands": .array(try ProjectSetup.missingCommands(scan).map { .string($0) }),
                "notes": .array(scan.notes.map { .string($0) }),
                "instructions": .string(instructions),
            ])
        } catch {
            return Self.failure(error)
        }
    }

    func initApply(_ args: AgentArguments) -> AgentResult {
        do {
            let setup = try setup(args).get()
            let scan = setup.scan
            // The layout already there wins, so nothing is written twice.
            guard let layout = try setup.layout ?? requestedLayout(args, scan) else {
                return .error(.usage("Say where the guide goes.", next: "cleat init --separate or cleat init --inline"))
            }
            let changes = try ProjectSetup.changes(scan, layout: layout, update: args.bool("update"))
            var notes = scan.notes
            let dryRun = args.bool("dryRun")
            if !dryRun {
                try ContextFileStore().apply(changes, root: scan.root).get()
                if let note = addProject(scan.root) { notes.append(note) }
            }
            return .data([
                "root": .string(scan.root), "layout": .string(layout.name), "dryRun": .bool(dryRun),
                "changes": .array(changes.map { ["path": .string($0.path), "action": .string($0.action.rawValue)] }),
                "runLines": .array(RunLines.find(in: scan.files).map(Self.json)),
                "notes": .array(notes.map { .string($0) }),
            ])
        } catch {
            return Self.failure(error)
        }
    }

    private func requestedLayout(_ args: AgentArguments, _ scan: ProjectScan) throws(SetupError) -> SetupLayout? {
        switch args.string("layout") {
        case "separate": .separate
        case "inline": .inline(try ProjectSetup.target(args.string("file"), in: scan))
        default: nil
        }
    }

    private func isProject(_ root: String) -> Bool {
        sources.projectRepository.projects.contains { URL(filePath: $0.path).standardizedFileURL == URL(filePath: root).standardizedFileURL }
    }

    /// Why the folder could not become a Project, else `nil`.
    private func addProject(_ root: String) -> String? {
        guard !isProject(root) else { return nil }
        switch sources.projectRepository.add(path: root) {
        case let .success(project):
            sources.projects.add(path: project.path)
            return nil
        case let .failure(error):
            return "Not added as a Project: \(error.message)"
        }
    }

    private static func failure(_ error: any Error) -> AgentResult {
        .error(.failed((error as? SetupError)?.message ?? error.localizedDescription))
    }

    private static func json(_ file: ContextFile) -> JSONValue {
        [
            "path": .string(file.path), "exists": .bool(file.contents != nil),
            "aliases": .array(file.aliases.map { .string($0) }),
        ]
    }

    private static func json(_ line: RunLine) -> JSONValue {
        ["file": .string(line.file), "line": .number(Double(line.line)), "text": .string(line.text)]
    }
}
