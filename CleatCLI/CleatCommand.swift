import ArgumentParser

/// `cleat`: what an agent in a terminal uses to run an app on a Device and read its logs. The
/// running Cleat does the work; this asks it over a local socket (ADR-0009).
@main
struct CleatCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "cleat",
        abstract: "Run apps on Devices and read their logs, through the Cleat app.",
        discussion: """
            Start with `cleat doctor`. Every command takes --json for one JSON object.

            Exit codes: 0 done, 1 failed, 2 usage (the options are listed), 3 Cleat cannot be reached, \
            4 not possible for this Run or Device, 5 timeout, 6 the Run ended first, \
            10 handoff: only the user can do the next step, in the Cleat window. Return the handoff \
            text to the user and wait.
            """,
        version: AppVersion.text,
        subcommands: [
            DoctorCommand.self, ProjectsCommand.self, ConfigsCommand.self, DevicesCommand.self, RunCommand.self,
            RunsCommand.self, RestartCommand.self, StopCommand.self, ReloadCommand.self, LogsCommand.self, OpenCommand.self, InitCommand.self,
        ])
}
