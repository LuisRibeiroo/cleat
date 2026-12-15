import Foundation

extension AgentCommandRouter {
    /// The Devices in the order of the window: the most recently used for a Run first. The list is
    /// refreshed first, unless `cached` asks for the last one.
    func devicesList(_ args: AgentArguments) async -> AgentResult {
        let devices = sources.devices
        let platform = args.string("platform")
        let kind = args.string("kind")
        let filter = platform.flatMap(DevicesViewModel.Filter.init(rawValue:)) ?? .all
        if platform != nil, filter == .all {
            return .error(.usage("Platform is ios or android.", next: "cleat devices --platform ios"))
        }
        if let kind, Device.Kind(rawValue: kind) == nil {
            return .error(.usage("Kind is physical, simulator or emulator.", next: "cleat devices --kind simulator"))
        }
        if !args.bool("cached") { await devices.refresh() }
        let rows = DevicesViewModel.rows(devices.devices, filter: filter, search: "", lastUsed: devices.lastUsed)
            .filter { kind == nil || $0.kind.rawValue == kind }
            .filter { !args.bool("ready") || $0.isReady }
        return .data([
            "devices": .array(rows.map { json($0, lastUsed: devices.lastUsed[$0.id]) }),
            "problems": .array(devices.failures.sorted { $0.key < $1.key }.map {
                ["source": .string($0.key), "message": .string($0.value.localizedDescription)]
            }),
        ])
    }

    func json(_ device: Device, lastUsed: Date?) -> JSONValue {
        [
            "id": .string(device.id), "name": .string(device.name), "platform": .string(device.platform.rawValue),
            "kind": .string(device.kind.rawValue), "state": .string(device.state.rawValue),
            "ready": .bool(device.isReady), "connection": JSONValue(device.connection?.rawValue),
            "osVersion": JSONValue(device.osVersion), "lastUsed": JSONValue(lastUsed?.agentText),
        ]
    }
}
