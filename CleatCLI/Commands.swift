import ArgumentParser

struct DoctorCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "doctor",
        abstract: "Check that Cleat is ready: Tool Paths, the Project of this folder, Devices.",
        discussion: "Example: cleat doctor")

    @OptionGroup var global: GlobalOptions

    func run() throws {
        try global.run("doctor", render: Render.doctor)
    }
}

struct ProjectsCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "projects",
        abstract: "List the Projects Cleat knows, or add a folder as one.",
        subcommands: [List.self, Add.self],
        defaultSubcommand: List.self)

    struct List: ParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "list", abstract: "List the Projects.", discussion: "Example: cleat projects")

        @OptionGroup var global: GlobalOptions

        func run() throws {
            try global.run("projects.list", render: Render.projects)
        }
    }

    struct Add: ParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "add", abstract: "Add a folder as a Project.", discussion: "Example: cleat projects add ~/work/app")

        @Argument(help: "The folder of the app.") var path: String
        @OptionGroup var global: GlobalOptions

        func run() throws {
            try global.run("projects.add", ["path": path], render: Render.projectAdded)
        }
    }
}

struct ConfigsCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "configs",
        abstract: "List the Run Configurations of a Project: what can run, and what needs a Device.",
        discussion: "Example: cleat configs --project my_app")

    @Option(name: .long, help: "The Project, by name, id or folder. Default: the one holding this folder.")
    var project: String?
    @Option(name: .long, help: "The worktree of the Project, by branch or folder. Default: the one holding this folder, else the folder added.")
    var worktree: String?
    @OptionGroup var global: GlobalOptions

    func run() throws {
        var arguments: [String: Any] = [:]
        if let project { arguments["project"] = project }
        if let worktree { arguments["worktree"] = worktree }
        try global.run("configs.list", arguments, render: Render.configs)
    }
}

struct DevicesCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "devices",
        abstract: "List Devices, the most recently used for a Run first.",
        discussion: "Example: cleat devices --platform ios --ready")

    @Option(name: .long, help: "ios or android.") var platform: String?
    @Option(name: .long, help: "physical, simulator or emulator.") var kind: String?
    @Flag(name: .long, help: "Only Devices ready to run on.") var ready = false
    @Flag(name: .long, help: "Skip the refresh and use the last list.") var cached = false
    @OptionGroup var global: GlobalOptions

    func run() throws {
        var arguments: [String: Any] = ["ready": ready, "cached": cached]
        if let platform { arguments["platform"] = platform }
        if let kind { arguments["kind"] = kind }
        try global.run("devices.list", arguments, render: Render.devices)
    }
}

struct RunsCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "runs",
        abstract: "List the active Runs and the last one, with their Log File.",
        discussion: "Example: cleat runs",
        aliases: ["status"])

    @Argument(help: "A Run id, the start of one, or latest. Default: all.") var runID: String?
    @OptionGroup var global: GlobalOptions

    func run() throws {
        try global.run("runs.list", runID.map { ["run": $0] } ?? [:], render: Render.runs)
    }
}

struct RunCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "run",
        abstract: "Start a Run Configuration on a Device, or restart the Run already there.",
        discussion: """
            Example: cleat run --project my_app --config main --device last

            Waits until the Run is up (--wait ready) or returns at once (--wait none). The answer has \
            the Run's id, its Log File and the command to read its logs. Closing this command never \
            stops the Run.
            """)

    @Option(name: .long, help: "The Project, by name, id or folder. Default: the one holding this folder.")
    var project: String?
    @Option(name: .long, help: "The worktree of the Project, by branch or folder. Default: the one holding this folder, else the folder added.")
    var worktree: String?
    @Option(name: .long, help: "The Run Configuration, by name or id. Default: the only one that can run.")
    var config: String?
    @Option(name: .long, help: "The Device, by id or name, or last for the one used before. Needed when the Run Configuration needs one.")
    var device: String?
    @Flag(name: .long, help: "Start another Run next to the one on this Device, instead of restarting it.")
    var new = false
    @Flag(name: .long, help: "Boot the Simulator or Emulator first, and wait for it.")
    var boot = false
    @Option(name: .long, help: "ready (default): until the Run is up. none: return at once.")
    var wait = "ready"
    @OptionGroup var global: GlobalOptions

    func run() throws {
        var arguments: [String: Any] = ["new": new, "boot": boot, "wait": wait]
        if let project { arguments["project"] = project }
        if let worktree { arguments["worktree"] = worktree }
        if let config { arguments["config"] = config }
        if let device { arguments["device"] = device }
        try global.run("run", arguments, waiting: 300, render: Render.run)
    }
}

struct RestartCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "restart", abstract: "Stop a Run and start it again on the same Device. It gets a new id.",
        discussion: "Example: cleat restart latest")

    @Argument(help: "A Run id, the start of one, or latest.") var runID = "latest"
    @Option(name: .long, help: "ready (default) or none.") var wait = "ready"
    @OptionGroup var global: GlobalOptions

    func run() throws {
        try global.run("restart", ["run": runID, "wait": wait], waiting: 300, render: Render.run)
    }
}

struct StopCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "stop", abstract: "Stop a Run, or every active Run with --all.",
        discussion: "Example: cleat stop latest")

    @Argument(help: "A Run id, the start of one, or latest.") var runID: String?
    @Flag(name: .long, help: "Stop every active Run.") var all = false
    @OptionGroup var global: GlobalOptions

    func run() throws {
        var arguments: [String: Any] = ["all": all]
        if let runID { arguments["run"] = runID }
        try global.run("stop", arguments, render: Render.run)
    }
}

struct ReloadCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "reload", abstract: "Hot reload a Flutter Run, or hot restart it with --full.",
        discussion: "Example: cleat reload latest --full")

    @Argument(help: "A Run id, the start of one, or latest.") var runID = "latest"
    @Flag(name: .long, help: "Hot restart instead of hot reload.") var full = false
    @OptionGroup var global: GlobalOptions

    func run() throws {
        try global.run("reload", ["run": runID, "full": full], render: Render.reload)
    }
}

struct LogsCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "logs",
        abstract: "Read a Run's logs: the last lines, a live stream, or wait for a line.",
        discussion: """
            Examples:
              cleat logs latest -n 50 --level error
              cleat logs latest --follow
              cleat logs latest --wait-for 'Reloaded' --timeout 60
              cleat logs latest --path

            --follow prints each new line until the Run ends, then exits with the Run's own result. \
            --wait-for exits 0 on the first new line that matches, 5 on the timeout, 6 if the Run ends \
            first; add --from-start to also test the lines already there. The Log File holds every \
            line, and `tail -f` on it works too. Lines carry no time, and plain command output has no \
            level: --level keeps only lines that have one, so use --grep for the rest.
            """)

    @Argument(help: "A Run id, the start of one, or latest.") var runID = "latest"
    @Option(name: .short, help: "How many of the last lines.") var n = 200
    @Option(name: .long, help: "debug, info, warning or error: this level and above.") var level: String?
    @Option(name: .long, help: "Only lines that match this regular expression.") var grep: String?
    @Flag(name: .long, help: "Keep reading: print each new line until the Run ends.") var follow = false
    @Option(name: .customLong("wait-for"), help: "Wait for a new line that matches this regular expression.") var waitFor: String?
    @Flag(name: .customLong("from-start"), help: "With --wait-for: also test the lines already there.") var fromStart = false
    @Flag(name: .long, help: "Print only the path of the Log File.") var path = false
    @Option(name: .long, help: "text (default) or ndjson, for --follow.") var format = "text"
    @OptionGroup var global: GlobalOptions

    func run() throws {
        guard ["text", "ndjson"].contains(format) else { throw ValidationError("--format is text or ndjson.") }
        var arguments: [String: Any] = ["run": runID, "n": n]
        if let level { arguments["level"] = level }
        if let grep { arguments["grep"] = grep }
        if path { return try global.run("logs.path", ["run": runID], render: Render.logPath) }
        if let waitFor {
            arguments["pattern"] = waitFor
            arguments["fromStart"] = fromStart
            return try global.run("logs.waitFor", arguments, waiting: 120, render: Render.match)
        }
        if follow { return try global.stream("logs.follow", arguments, ndjson: format == "ndjson") }
        try global.run("logs", arguments, render: Render.logs)
    }
}

struct OpenCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "open",
        abstract: "Bring a screen of Cleat forward for the user: devices, projects, logs, settings or onboarding.",
        discussion: "Example: cleat open settings\n\nUse it with a handoff (exit 10): the user lands on the screen where the next step is.")

    @Argument(help: "devices, projects, logs, settings or onboarding.") var screen: String
    @OptionGroup var global: GlobalOptions

    func run() throws {
        try global.run("open", ["screen": screen]) { "Opened \($0["opened"] as? String ?? screen)." }
    }
}
