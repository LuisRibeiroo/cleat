import Foundation

/// Reads `devicectl list devices --json-output`. Xcode 27 writes the new `properties`
/// object next to the deprecated `*Properties` ones; both are accepted.
enum DevicectlParser {
    private struct Response: Decodable {
        var result: Result
    }

    private struct Result: Decodable {
        var devices: [Record]
    }

    private struct Record: Decodable {
        var identifier: String
        var properties: Properties?
        var connectionProperties: Connection?
        var deviceProperties: State?
        var hardwareProperties: Hardware?
    }

    private struct Properties: Decodable {
        var connection: Connection?
        var hardware: Hardware?
        var software: Software?
        var state: State?
    }

    private struct Connection: Decodable {
        var state: String?
        var tunnelState: String?
        var transportType: String?
    }

    private struct Hardware: Decodable {
        var reality: String?
        var platform: String?
        var udid: String?
        var marketingName: String?
    }

    private struct Software: Decodable {
        var osVersionNumber: Version?
    }

    private struct Version: Decodable {
        var stringValue: String?
    }

    private struct State: Decodable {
        var name: String?
        var osVersionNumber: String?
    }

    /// Physical iPhones and iPads. `devicectl` also lists Simulators, which are skipped.
    static func devices(from data: Data) throws(ToolError) -> [Device] {
        guard let response = try? JSONDecoder().decode(Response.self, from: data) else {
            throw .unreadableOutput("devicectl")
        }
        return response.result.devices.compactMap(device)
    }

    private static func device(_ record: Record) -> Device? {
        let hardware = record.properties?.hardware ?? record.hardwareProperties
        guard hardware?.reality == "physical", hardware?.platform == "iOS" else { return nil }
        let connection = record.properties?.connection ?? record.connectionProperties
        let state = record.properties?.state ?? record.deviceProperties
        let udid = hardware?.udid ?? record.identifier
        let link: Device.Connection = connection?.transportType == "wired" ? .usb : .wifi
        let version = record.properties?.software?.osVersionNumber?.stringValue ?? state?.osVersionNumber
        // `disconnected` only means no tunnel is open; `devicectl` opens one on demand.
        let reachable = (connection?.state ?? connection?.tunnelState) != "unavailable"
        return Device(
            id: "\(udid):\(link.rawValue)", toolID: udid,
            name: state?.name ?? hardware?.marketingName ?? udid,
            platform: .ios, kind: .physical, connection: link,
            state: reachable ? .connected : .unavailable,
            osVersion: version.map { "iOS \($0)" })
    }
}
