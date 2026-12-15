import Foundation
import Testing
@testable import Cleat

/// The contract the command line relies on: the JSON keys, the exit codes and the handoff shape.
struct AgentProtocolTests {
    private func object(_ response: AgentResponse) throws -> [String: Any] {
        let data = try JSONEncoder().encode(response)
        return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    @Test func aRequestNeedsOnlyACommand() throws {
        let request = try JSONDecoder().decode(AgentRequest.self, from: Data(#"{"command":"ping"}"#.utf8))
        #expect(request.command == "ping")
        #expect(request.args.isEmpty)
        #expect(request.id == nil)
    }

    @Test func aRequestWithoutACommandIsRefused() {
        #expect(throws: (any Error).self) { try JSONDecoder().decode(AgentRequest.self, from: Data("{}".utf8)) }
    }

    @Test func successCarriesDataAndExitZero() throws {
        let json = try object(.success(["a": 1], id: "7"))
        #expect(json["ok"] as? Bool == true)
        #expect(json["exit"] as? Int == 0)
        #expect(json["id"] as? String == "7")
        #expect((json["data"] as? [String: Any])?["a"] as? Int == 1)
    }

    @Test(arguments: [
        (AgentError.Code.failed, 1), (.usage, 2), (.unsupported, 4), (.timeout, 5), (.ended, 6),
    ])
    func eachErrorCodeHasItsExitCode(code: AgentError.Code, exit: Int) throws {
        let error = AgentError(code: code, message: "m", next: "cleat doctor")
        let json = try object(.failure(error))
        #expect(json["ok"] as? Bool == false)
        #expect(json["exit"] as? Int == exit)
        let body = try #require(json["error"] as? [String: Any])
        #expect(body["code"] as? String == code.rawValue)
        #expect(body["next"] as? String == "cleat doctor")
    }

    @Test func aHandoffExitsTenAndKeepsItsData() throws {
        let handoff = AgentHandoff(where: "Cleat › Settings", why: "Tool missing", then: "cleat doctor", open: "cleat open settings")
        let json = try object(.handoff(handoff, data: ["checks": []]))
        #expect(json["exit"] as? Int == 10)
        #expect(json["ok"] as? Bool == false)
        let body = try #require(json["handoff"] as? [String: Any])
        #expect(body["needs"] as? String == "user")
        #expect(body["where"] as? String == "Cleat › Settings")
        #expect(body["then"] as? String == "cleat doctor")
        #expect(json["data"] != nil)
    }

    @Test func jsonValuesRoundTrip() throws {
        let value: JSONValue = ["a": [1, "x", true, .null], "b": .string("é")]
        let data = try JSONEncoder().encode(value)
        #expect(try JSONDecoder().decode(JSONValue.self, from: data) == value)
    }

    @Test func emptyArgumentsAreNoValue() {
        let args = AgentArguments(["project": "  ", "ready": true, "cwd": "/tmp"])
        #expect(args.string("project") == nil)
        #expect(args.bool("ready"))
        #expect(!args.bool("missing"))
        #expect(args.workingFolder == "/tmp")
    }
}
