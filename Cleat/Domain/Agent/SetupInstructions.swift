import Foundation

/// What `cleat init` answers inside an LLM agent: nothing is written, and the agent is told what
/// to change, so the edit follows the project's own patterns.
enum SetupInstructions {
    static func text(
        scan: ProjectScan, layout: SetupLayout?, runLines: [RunLine], isProject: Bool, update: Bool
    ) -> String {
        var steps = [layoutStep(layout), keepStep(update: update), contentStep(layout)]
        if !runLines.isEmpty {
            steps.append("Propose replacing the run instructions listed above with `cleat`, and change only what the user approves.")
        }
        if !isProject {
            steps.append("Run `cleat projects add \(scan.root.shellQuoted)`, so Cleat knows this project.")
        }
        steps.append("Run `cleat init` again. Done when it answers that the project is already set up.")
        let numbered = steps.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
        return """
            You are running inside an LLM agent, so `cleat init` wrote nothing. Make the change yourself.

            Folder: \(scan.root)
            \(filesText(scan))\(runLinesText(runLines))

            Steps:
            \(numbered)

            --- guide ---
            \(MarkedBlock.wrap(CleatGuide.guide))

            --- short rule, for every other context file (fix the link's path from that file) ---
            \(MarkedBlock.wrap(CleatGuide.rule(link: guideName(layout))))
            """
    }

    private static func filesText(_ scan: ProjectScan) -> String {
        var lines = scan.files.map { file in
            let links = file.aliases.isEmpty ? "" : " (\(file.aliases.joined(separator: ", ")): links to it; edit only this one)"
            return "  \(file.path)\(links)\(file.contents == nil ? newFileNote(file.path) : "")"
        }
        if scan.separate != nil { lines.append("  \(ProjectSetup.separateName)") }
        lines += scan.notes.map { "  note: \($0)" }
        guard !scan.files.isEmpty else {
            return (["Context files: none. Propose \(ProjectSetup.primaryName), with CLAUDE.md as a symbolic link to it."] + lines)
                .joined(separator: "\n")
        }
        return (["Context files:"] + lines).joined(separator: "\n")
    }

    private static func newFileNote(_ path: String) -> String {
        path.hasSuffix(".mdc")
            ? " (to create, with `alwaysApply: true` in its front matter)" : " (to create, inside the rules folder)"
    }

    private static func runLinesText(_ lines: [RunLine]) -> String {
        guard !lines.isEmpty else { return "" }
        return "\nRun instructions to review:\n" + lines.map { "  \($0.file):\($0.line): \($0.text)" }.joined(separator: "\n")
    }

    private static func layoutStep(_ layout: SetupLayout?) -> String {
        switch layout {
        case .separate: "The guide already lives in \(ProjectSetup.separateName): keep it there."
        case let .inline(path): "The guide already lives in \(path): keep it there."
        case nil:
            "Before creating or editing any file, ask the user: put the guide in a separate \(ProjectSetup.separateName), or inside an existing context file (and which one)? Wait for the answer."
        }
    }

    private static func keepStep(update: Bool) -> String {
        let keep = "Follow the project's language, heading levels and structure. Keep the `cleat` command names as written, and put each marker alone on its line."
        return update
            ? "Update: replace only what is between the two Cleat markers with the text below. \(keep)"
            : "Keep everything that is already there; only add what is missing, between the two Cleat markers. \(keep)"
    }

    private static func contentStep(_ layout: SetupLayout?) -> String {
        "Put the guide below in \(layout.map { _ in guideName(layout) } ?? "the place the user chose"), and the short rule in every other context file."
    }

    private static func guideName(_ layout: SetupLayout?) -> String {
        if case let .inline(path) = layout { return path }
        return ProjectSetup.separateName
    }
}
