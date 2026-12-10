import Foundation

/// A phone advertising Wireless debugging.
struct AdbService: Identifiable, Hashable, Sendable {
    var name: String
    var isPairing: Bool
    /// `ip:port`.
    var address: String

    var id: String { "\(name) \(isPairing) \(address)" }
}

/// `adb mdns`, `adb pair` and `adb connect` (US-008).
@MainActor
struct WirelessService {
    let tools: any ToolInvoking

    func services() async -> Result<[AdbService], ToolError> {
        await tools.run(.adb, ["mdns", "services"], timeout: .seconds(15)).map { Self.parse($0.text) }
    }

    static func parse(_ text: String) -> [AdbService] {
        text.lines.compactMap { line in
            let fields = line.split(whereSeparator: \.isWhitespace).map(String.init)
            guard fields.count >= 3, fields[1].hasPrefix("_adb") else { return nil }
            return AdbService(name: fields[0], isPairing: fields[1].contains("pairing"), address: fields[2])
        }
    }

    func pair(address: String, code: String) async -> Result<String, ToolError> {
        await answer(["pair", address, code], success: "Successfully paired")
    }

    func connect(address: String) async -> Result<String, ToolError> {
        await answer(["connect", address], success: "connected to")
    }

    /// Both commands may exit 0 on failure, so the text decides. It is shown verbatim.
    private func answer(_ arguments: [String], success: String) async -> Result<String, ToolError> {
        await tools.run(.adb, arguments, timeout: .seconds(30)).flatMap { output in
            let text = output.diagnostic
            let succeeded = text.lines.contains { $0.hasPrefix(success) || $0.hasPrefix("already \(success)") }
            return succeeded ? .success(text) : .failure(.failed(message: text, exitCode: output.exitCode))
        }
    }
}
