// Adapted from launchdot (MIT License, Copyright (c) 2026 Samuel Brandani).
import Foundation

struct AdbEntry: Equatable, Sendable {
    var serial: String
    var state: String
    var model: String?

    var isEmulator: Bool { serial.hasPrefix("emulator-") }

    /// A Wi-Fi serial is `ip:port` or the mDNS name of Wireless debugging.
    var connection: Device.Connection {
        serial.contains("._adb") || serial.contains(":") ? .wifi : .usb
    }

    var deviceState: Device.State {
        switch state {
        case "device": isEmulator ? .booted : .connected
        case "unauthorized", "authorizing": .unauthorized
        default: .offline
        }
    }
}

enum AdbParser {
    private static let header = "List of devices attached"

    /// `adb devices -l`. The server may print daemon notices before the header.
    static func devices(from text: String) -> [AdbEntry] {
        let lines = text.lines
        guard let start = lines.firstIndex(where: { $0.hasPrefix(header) }) else { return [] }
        return lines[(start + 1)...].compactMap(entry)
    }

    /// `adb emu avd name` answers with the name followed by `OK`.
    static func avdName(from text: String) -> String? {
        text.lines.map(\.trimmed).first { !$0.isEmpty && $0 != "OK" }
    }

    private static func entry(_ line: String) -> AdbEntry? {
        let tokens = line.split(whereSeparator: \.isWhitespace).map(String.init)
        guard tokens.count >= 2 else { return nil }
        let model = tokens.first { $0.hasPrefix("model:") }.map {
            $0.dropFirst("model:".count).replacingOccurrences(of: "_", with: " ")
        }
        // "no permissions" is two words; either way the Device is offline.
        return AdbEntry(serial: tokens[0], state: tokens[1], model: model)
    }
}

enum AvdParser {
    /// `emulator -list-avds`, skipping the log lines some versions print. AVD names have
    /// no spaces.
    static func names(from text: String) -> [String] {
        text.lines.map(\.trimmed).filter { !$0.isEmpty && !$0.contains(" ") && !$0.contains("|") }
    }

    /// `key=value` lines of an AVD's `.ini` files.
    static func ini(from text: String) -> [String: String] {
        var values: [String: String] = [:]
        for line in text.lines {
            guard let separator = line.firstIndex(of: "=") else { continue }
            values[String(line[..<separator]).trimmed] = String(line[line.index(after: separator)...]).trimmed
        }
        return values
    }
}
