/// Talks to one `flutter run --machine`: turns its events into log lines and sends it
/// reload and restart.
@MainActor
final class FlutterDaemon {
    private let process: any RunningProcess
    private weak var run: Run?
    /// Flutter gave up looking for the Device of `-d`.
    private(set) var deviceNotFound = false
    private var appID: String?
    private var lastRequestID = 0
    private var pending: [Int: CheckedContinuation<String?, Never>] = [:]

    init(process: any RunningProcess, run: Run) {
        self.process = process
        self.run = run
    }

    func handle(_ lines: [ParsedLine]) -> [ParsedLine] {
        lines.flatMap(translate)
    }

    /// Returns why it failed, or `nil`.
    func restart(fullRestart: Bool) async -> String? {
        guard let appID else { return "The app has not started." }
        lastRequestID += 1
        let id = lastRequestID
        let params: [String: Any] = ["appId": appID, "fullRestart": fullRestart, "pause": false]
        return await withCheckedContinuation { continuation in
            pending[id] = continuation
            process.write(FlutterMachine.command(id: id, method: "app.restart", params: params))
        }
    }

    /// The process ended; nothing will answer anymore.
    func close() {
        pending.values.forEach { $0.resume(returning: "The Run ended.") }
        pending = [:]
    }

    private func translate(_ line: ParsedLine) -> [ParsedLine] {
        switch FlutterMachine.message(from: line.text) {
        case nil:
            if FlutterDeviceSearch.isNotFound(line.text) { deviceNotFound = true }
            return [line]
        case let .response(id, error):
            pending.removeValue(forKey: id)?.resume(returning: error)
            return error.map { [ParsedLine(text: $0, level: .error)] } ?? []
        case let .event(name, params):
            return lines(for: name, params)
        }
    }

    private func lines(for event: String, _ params: [String: Any]) -> [ParsedLine] {
        switch event {
        case "app.start":
            appID = params["appId"] as? String
            return []
        case "app.started":
            run?.accept(self)
            return [ParsedLine(text: "App started.")]
        case "app.log":
            return Self.split(params["log"], level: params["error"] as? Bool == true ? .error : nil)
                + Self.split(params["stackTrace"], level: .error)
        case "app.progress":
            return Self.split(params["message"], level: nil)
        case "daemon.logMessage":
            let level: LogLevel? = switch params["level"] as? String {
            case "error": .error
            case "warning": .warning
            default: nil
            }
            return Self.split(params["message"], level: level)
        case "daemon.showMessage":
            return Self.split(params["message"], level: .warning)
        case "app.stop":
            return Self.split(params["error"], level: .error)
        default:
            return []
        }
    }

    private static func split(_ value: Any?, level: LogLevel?) -> [ParsedLine] {
        guard let text = value as? String, !text.isEmpty else { return [] }
        return text.trimmingSuffix("\n").lines.map { ParsedLine(text: $0, level: level) }
    }
}
