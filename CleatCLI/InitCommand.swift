import ArgumentParser
import Foundation

struct InitCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "init",
        abstract: "Set up a project so its agents run the app and read logs through Cleat.",
        discussion: """
            Examples:
              cleat init
              cleat init --separate --dry-run

            In a terminal it asks where the guide goes (a separate CLEAT.md, or inside an existing \
            context file such as AGENTS.md) and writes it. Inside an LLM agent it writes nothing: it \
            prints instructions for the agent to make the change. Nothing already written is removed.
            """)

    @Argument(help: "A folder of the project. Default: this folder.") var path: String?
    @Flag(name: .long, help: "Put the guide in CLEAT.md, without asking.") var separate = false
    @Flag(name: .long, help: "Put the guide inside a context file, without asking.") var inline = false
    @Option(name: .long, help: "With --inline: which context file. Default: the first found.") var file: String?
    @Flag(name: .long, help: "Replace what is between the Cleat markers with the current guide.") var update = false
    @Flag(name: .customLong("dry-run"), help: "Show what would change, and write nothing.") var dryRun = false
    @OptionGroup var global: GlobalOptions

    func validate() throws {
        if separate && inline { throw ValidationError("--separate and --inline cannot go together.") }
        if separate && file != nil { throw ValidationError("--file goes with --inline.") }
    }

    func run() throws {
        var arguments: [String: Any] = ["update": update, "dryRun": dryRun]
        if let path { arguments["path"] = path }
        let found = try global.ask("init.inspect", arguments)
        guard found.exit == 0, let data = found.data else {
            Output.print(found, json: global.json) { _ in "" }
            throw ExitCode(found.exit)
        }
        let done = data["configured"] as? Bool == true && !update
        if Caller.isAgent {
            return Output.print(found, json: global.json) { done ? Render.alreadySetUp($0) : $0["instructions"] as? String ?? "" }
        }
        if done { return Output.print(found, json: global.json, render: Render.alreadySetUp) }
        arguments.merge(try choice(data)) { _, new in new }
        try global.run("init.apply", arguments, render: Render.initChanges)
    }

    /// Where the guide goes: what is already there, else the flags, else the answer to a question.
    private func choice(_ data: [String: Any]) throws -> [String: Any] {
        guard data["layout"] as? String == nil else { return [:] }
        let files = (data["files"] as? [[String: Any]] ?? []).compactMap { $0["path"] as? String }
        var layout = separate ? "separate" : inline ? "inline" : nil
        if layout == nil {
            let inside = files.isEmpty ? "AGENTS.md (created)" : "an existing file (\(files.joined(separator: ", ")))"
            layout = try ask("Where should the Cleat guide go?", ["A separate CLEAT.md", "Inside \(inside)"]) == 0 ? "separate" : "inline"
        }
        var chosen: [String: Any] = ["layout": layout ?? "separate"]
        if layout == "inline" {
            if let file { chosen["file"] = file } else if files.count > 1, !inline {
                chosen["file"] = files[try ask("Which file?", files)]
            }
        }
        return chosen
    }

    /// A numbered question on stderr, asked until the answer is one of the numbers.
    private func ask(_ question: String, _ options: [String]) throws -> Int {
        let list = options.enumerated().map { "  \($0.offset + 1)) \($0.element)" }.joined(separator: "\n")
        while true {
            FileHandle.standardError.write(Data("\(question)\n\(list)\n> ".utf8))
            guard let answer = readLine() else { throw ExitCode(2) }
            if let number = Int(answer.trimmingCharacters(in: .whitespaces)), options.indices.contains(number - 1) {
                return number - 1
            }
        }
    }
}
