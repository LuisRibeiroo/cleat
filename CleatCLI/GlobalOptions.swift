import ArgumentParser
import Foundation

/// The options every command takes.
struct GlobalOptions: ParsableArguments {
    @Flag(name: .long, help: "Print the answer as one JSON object.")
    var json = false

    @Flag(name: .customLong("no-launch"), help: "Exit with code 3 when Cleat is not running, instead of opening it.")
    var noLaunch = false

    @Option(name: .long, help: "Seconds to wait: for an answer, or for a Run to come up. Default 60, and 300 for run and restart.")
    var timeout: Int?

    @Option(name: .long, help: ArgumentHelp("The socket of the app, for a build that is not installed.", visibility: .hidden))
    var socket: String?

    var socketPath: String {
        socket ?? ProcessInfo.processInfo.environment["CLEAT_SOCKET"]
            ?? NSHomeDirectory() + "/Library/Application Support/Cleat/agent.sock"
    }

    /// Sends one command and prints the answer, then exits with the code the app chose.
    /// `waiting` is for a command that can take minutes (a build, a log line to come): the app waits
    /// for `--timeout` (`defaultSeconds` unless given) and this side listens a little longer.
    func run(_ command: String, _ arguments: [String: Any] = [:], waiting defaultSeconds: Int? = nil, render: ([String: Any]) -> String) throws {
        let reply = try ask(command, arguments, waiting: defaultSeconds)
        Output.print(reply, json: json, render: render)
        if reply.exit != 0 { throw ExitCode(reply.exit) }
    }

    /// Sends one command and returns the answer without printing it, for a command of two steps.
    func ask(_ command: String, _ arguments: [String: Any] = [:], waiting defaultSeconds: Int? = nil) throws -> Reply {
        var arguments = arguments
        arguments["cwd"] = FileManager.default.currentDirectoryPath
        var listen = timeout ?? 60
        if let defaultSeconds {
            let seconds = timeout ?? defaultSeconds
            arguments["timeout"] = seconds
            listen = seconds + 30
        }
        do {
            return try AppConnection(options: self).send(command: command, arguments: arguments, listenSeconds: listen)
        } catch let error as ConnectionError {
            Output.print(error: error, json: json)
            throw ExitCode(3)
        }
    }

    /// Prints each line of a stream as it arrives, then exits with the code of the last one.
    func stream(_ command: String, _ arguments: [String: Any], ndjson: Bool) throws {
        var arguments = arguments
        arguments["cwd"] = FileManager.default.currentDirectoryPath
        if let timeout { arguments["timeout"] = timeout }
        do {
            let exit = try AppConnection(options: self).stream(command: command, arguments: arguments, silenceSeconds: 0) { reply in
                Output.printStreamed(reply, ndjson: ndjson || json)
            }
            if exit != 0 { throw ExitCode(exit) }
        } catch let error as ConnectionError {
            Output.print(error: error, json: json)
            throw ExitCode(3)
        }
    }
}
