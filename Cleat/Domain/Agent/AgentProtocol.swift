import Foundation

/// One line the command sends to the app, as JSON.
struct AgentRequest: Codable, Equatable, Sendable {
    var id: String?
    var command: String
    var args: [String: JSONValue] = [:]

    init(id: String? = nil, command: String, args: [String: JSONValue] = [:]) {
        self.id = id
        self.command = command
        self.args = args
    }

    /// `id` and `args` may be left out, so a request can be typed by hand: `{"command":"ping"}`.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decodeIfPresent(String.self, forKey: .id)
        command = try values.decode(String.self, forKey: .command)
        args = try values.decodeIfPresent([String: JSONValue].self, forKey: .args) ?? [:]
    }
}

/// Why a command could not do what was asked. `next` is the command to try instead.
struct AgentError: Codable, Equatable, Sendable, Error {
    enum Code: String, Codable, Sendable {
        /// The operation failed.
        case failed
        /// The arguments do not say enough, or say something wrong: the options are listed.
        case usage
        /// Not possible for this Run or Device.
        case unsupported
        case timeout
        /// The Run ended before the wait finished.
        case ended

        var exit: Int32 {
            switch self {
            case .failed: 1
            case .usage: 2
            case .unsupported: 4
            case .timeout: 5
            case .ended: 6
            }
        }
    }

    var code: Code
    var message: String
    var next: String?

    static func usage(_ message: String, next: String? = nil) -> AgentError {
        AgentError(code: .usage, message: message, next: next)
    }

    static func failed(_ message: String, next: String? = nil) -> AgentError {
        AgentError(code: .failed, message: message, next: next)
    }
}

/// The next step belongs to the user, because only the UI can do it (see `prd-cli.md`). It says
/// where, why, and the command to run afterwards.
struct AgentHandoff: Codable, Equatable, Sendable {
    static let exit: Int32 = 10

    var needs = "user"
    /// The screen, as the user finds it: "Cleat › Settings › Tool Paths".
    var `where`: String
    var why: String
    var then: String?
    /// The `cleat open` call that brings that screen forward.
    var open: String?
}

/// One line the app sends back: `data`, or an `error`, or a `handoff` (which may carry `data`). `exit` is the
/// code the command exits with, so the table lives only here.
struct AgentResponse: Codable, Equatable, Sendable {
    var id: String?
    var ok: Bool
    var data: JSONValue?
    var error: AgentError?
    var handoff: AgentHandoff?
    var exit: Int32?

    static func success(_ data: JSONValue, id: String? = nil) -> AgentResponse {
        AgentResponse(id: id, ok: true, data: data, exit: 0)
    }

    /// A failure may carry what is known, such as the Run that failed and where its logs are.
    static func failure(_ error: AgentError, data: JSONValue? = nil, id: String? = nil) -> AgentResponse {
        AgentResponse(id: id, ok: false, data: data, error: error, exit: error.code.exit)
    }

    /// A handoff may carry the data gathered so far, such as the checks of `doctor`.
    static func handoff(_ handoff: AgentHandoff, data: JSONValue? = nil, id: String? = nil) -> AgentResponse {
        AgentResponse(id: id, ok: false, data: data, handoff: handoff, exit: AgentHandoff.exit)
    }
}

/// What a command handler produces; the router adds the request's id.
enum AgentResult: Sendable {
    case data(JSONValue)
    case error(AgentError, data: JSONValue? = nil)
    case handoff(AgentHandoff, data: JSONValue? = nil)

    func response(id: String?) -> AgentResponse {
        switch self {
        case let .data(value): .success(value, id: id)
        case let .error(error, data): .failure(error, data: data, id: id)
        case let .handoff(handoff, data): .handoff(handoff, data: data, id: id)
        }
    }
}
