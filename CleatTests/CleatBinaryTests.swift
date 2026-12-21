import Foundation
import Testing
@testable import Cleat

/// The built `cleat` against a server of canned answers: what an agent sees, its output and its
/// exit code. The binary comes from the app bundle that hosts the tests.
struct CleatBinaryTests {
    private struct Outcome {
        var exit: Int32
        var out: String
        var err: String
    }

    private var binary: URL { Bundle.main.bundleURL.appending(path: "Contents/Helpers/cleat") }

    private func call(_ arguments: [String], socket: String) throws -> Outcome {
        let process = Process()
        process.executableURL = binary
        process.arguments = arguments + ["--socket", socket]
        var environment = ProcessInfo.processInfo.environment
        environment["CLEAT_SOCKET"] = nil
        process.environment = environment
        let out = Pipe()
        let err = Pipe()
        process.standardOutput = out
        process.standardError = err
        try process.run()
        let stdout = out.fileHandleForReading.readDataToEndOfFile()
        let stderr = err.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return Outcome(
            exit: process.terminationStatus, out: String(decoding: stdout, as: UTF8.self),
            err: String(decoding: stderr, as: UTF8.self))
    }

    private func serve(_ handler: @escaping AgentHandler) throws -> (path: String, server: AgentSocketServer) {
        let path = "/tmp/cleat-bin-\(UUID().uuidString.prefix(8)).sock"
        let server = AgentSocketServer(path: path, handler: handler)
        try server.start()
        return (path, server)
    }

    private static let run: JSONValue = [
        "id": "AB12CD34-0000-0000-0000-000000000000", "state": "running", "project": "app", "config": "main",
        "device": ["id": "d1", "name": "Work iPhone"], "logFile": "/tmp/x.log", "logs": "cleat logs ab12cd34",
        "canReload": false,
    ]

    private let canned: AgentHandler = { request, channel in
        switch request.command {
        case "projects.list":
            channel.send(.success(["projects": [["name": "app", "stacks": ["flutter"], "path": "/work/app"]]], id: request.id))
        case "doctor":
            let handoff = AgentHandoff(where: "Cleat › Settings › Tool Paths", why: "adb not set", then: "cleat doctor", open: "cleat open settings")
            channel.send(.handoff(handoff, data: ["ok": false, "checks": []], id: request.id))
        case "init.inspect":
            channel.send(.success(["configured": false, "instructions": "Ask the user first."], id: request.id))
        case "init.apply":
            channel.send(.failure(.failed("wrote files"), id: request.id))
        case "logs.follow":
            channel.send(.success(["event": "line", "id": 1, "level": .null, "text": "first"], id: request.id))
            channel.send(.success(["event": "line", "id": 2, "level": "error", "text": "second"], id: request.id))
            channel.send(AgentResponse(id: request.id, ok: false, data: ["event": "run-ended", "run": CleatBinaryTests.run], exit: 1))
        default:
            channel.send(.failure(.usage("Unknown command.", next: "cleat --help"), id: request.id))
        }
    }

    @Test func anAppThatIsNotRunningIsExitThree() throws {
        let socket = "/tmp/cleat-none-\(UUID().uuidString.prefix(6)).sock"
        let outcome = try call(["runs", "--no-launch"], socket: socket)
        #expect(outcome.exit == 3 && outcome.out.isEmpty)
        #expect(outcome.err.hasPrefix("error: Cleat is not running"))
        #expect(try call(["runs", "--no-launch", "--json"], socket: socket).out.contains(#""code":"unreachable""#))
    }

    @Test func dataGoesToStdoutAsATableOrAsTheAppsJSON() throws {
        let (path, server) = try serve(canned)
        defer { server.stop() }
        let table = try call(["projects"], socket: path)
        #expect(table.exit == 0 && table.out.contains("PROJECT") && table.err.isEmpty)
        let json = try call(["projects", "--json"], socket: path)
        let object = try #require(try JSONSerialization.jsonObject(with: Data(json.out.utf8)) as? [String: Any])
        #expect(((object["data"] as? [String: Any])?["projects"] as? [Any])?.count == 1)
    }

    @Test func aHandoffExitsTenAndStartsWithNeedsUser() throws {
        let (path, server) = try serve(canned)
        defer { server.stop() }
        let outcome = try call(["doctor"], socket: path)
        #expect(outcome.exit == 10)
        #expect(outcome.err.hasPrefix("NEEDS USER: adb not set"))
        #expect(outcome.err.contains("where: Cleat › Settings › Tool Paths"))
        #expect(outcome.err.contains("then: cleat doctor"))
        #expect(outcome.err.contains("open: cleat open settings"))
        let json = try call(["doctor", "--json"], socket: path)
        #expect(json.exit == 10)
        #expect(json.out.contains(#""needs":"user""#))
    }

    @Test func aStreamPrintsEachLineThenExitsWithTheRunsResult() throws {
        let (path, server) = try serve(canned)
        defer { server.stop() }
        let text = try call(["logs", "--follow"], socket: path)
        #expect(text.out == "first\nsecond\n")
        #expect(text.err.contains("run-ended: running (exit 1)"))
        #expect(text.exit == 1)
        let ndjson = try call(["logs", "--follow", "--format", "ndjson"], socket: path)
        let records = ndjson.out.split(separator: "\n")
        #expect(records.count == 3)
        #expect(records.last?.contains(#""event":"run-ended""#) == true)
        #expect(ndjson.exit == 1)
    }

    /// The tests have no terminal, which is what an LLM agent's shell looks like.
    @Test func initWritesNothingWithoutAPersonAtATerminal() throws {
        let (path, server) = try serve(canned)
        defer { server.stop() }
        let outcome = try call(["init", "--separate"], socket: path)
        #expect(outcome.exit == 0 && outcome.out == "Ask the user first.\n")
    }
}
