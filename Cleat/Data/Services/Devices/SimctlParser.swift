// Adapted from launchdot (MIT License, Copyright (c) 2026 Samuel Brandani).
import Foundation

struct SimulatorDeviceType: Identifiable, Hashable, Sendable {
    var id: String
    var name: String
}

struct SimulatorRuntime: Identifiable, Hashable, Sendable {
    var id: String
    var name: String
    var version: String
    var supportedDeviceTypes: [SimulatorDeviceType]
}

/// Reads `simctl list -j`.
enum SimctlParser {
    private static let iosRuntime = ".iOS-"

    private struct Response: Decodable {
        var devices: [String: [DeviceRecord]]?
        var runtimes: [RuntimeRecord]?
    }

    private struct DeviceRecord: Decodable {
        var udid: String
        var name: String
        var state: String
        var isAvailable: Bool?
    }

    private struct RuntimeRecord: Decodable {
        var identifier: String
        var name: String
        var version: String
        var isAvailable: Bool?
        var supportedDeviceTypes: [DeviceTypeRecord]?
    }

    private struct DeviceTypeRecord: Decodable {
        var identifier: String
        var name: String
    }

    /// Available iOS Simulators, newest runtime first, then by name.
    static func simulators(from data: Data) throws(ToolError) -> [Device] {
        let response = try decode(data)
        guard let groups = response.devices else { throw .unreadableOutput("simctl") }
        let versions = Dictionary(
            (response.runtimes ?? []).map { ($0.identifier, $0.version) }, uniquingKeysWith: { first, _ in first })
        return groups
            .filter { $0.key.contains(iosRuntime) }
            .flatMap { runtime, records in
                let version = versions[runtime] ?? fallbackVersion(runtime)
                return records.filter { $0.isAvailable != false }.map { device($0, version: version) }
            }
            .sorted { first, second in
                if first.osVersion != second.osVersion {
                    return (first.osVersion ?? "").compare(second.osVersion ?? "", options: .numeric) == .orderedDescending
                }
                return first.name.localizedStandardCompare(second.name) == .orderedAscending
            }
    }

    /// Available iOS runtimes, newest first, one per identifier.
    static func runtimes(from data: Data) throws(ToolError) -> [SimulatorRuntime] {
        guard let records = try decode(data).runtimes else { throw .unreadableOutput("simctl") }
        return records
            .filter { $0.identifier.contains(iosRuntime) && $0.isAvailable != false }
            .map { record in
                SimulatorRuntime(
                    id: record.identifier, name: record.name, version: record.version,
                    supportedDeviceTypes: (record.supportedDeviceTypes ?? []).map {
                        SimulatorDeviceType(id: $0.identifier, name: $0.name)
                    })
            }
            .sorted { $0.version.compare($1.version, options: .numeric) == .orderedDescending }
    }

    private static func decode(_ data: Data) throws(ToolError) -> Response {
        guard let response = try? JSONDecoder().decode(Response.self, from: data) else {
            throw .unreadableOutput("simctl")
        }
        return response
    }

    private static func device(_ record: DeviceRecord, version: String) -> Device {
        Device(
            id: record.udid, toolID: record.udid, name: record.name, platform: .ios, kind: .simulator,
            state: state(record.state), osVersion: "iOS \(version)")
    }

    private static func state(_ value: String) -> Device.State {
        switch value {
        case "Booted": .booted
        case "Shutdown": .shutdown
        case "Booting": .booting
        case "Shutting Down": .shuttingDown
        default: .unavailable
        }
    }

    /// `...SimRuntime.iOS-27-2` to `27.2`, for output without the runtimes list.
    private static func fallbackVersion(_ identifier: String) -> String {
        let tail = identifier.components(separatedBy: iosRuntime).last ?? identifier
        return tail.split(separator: "-").prefix(2).joined(separator: ".")
    }
}
