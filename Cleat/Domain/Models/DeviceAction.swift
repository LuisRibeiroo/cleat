/// Lifecycle actions on a Virtual Device (US-005 to US-007).
enum DeviceAction: String, CaseIterable, Sendable {
    case boot, coldBoot, shutDown, wipe, delete

    var title: String {
        switch self {
        case .boot: "Boot"
        case .coldBoot: "Cold Boot"
        case .shutDown: "Shut Down"
        case .wipe: "Wipe Data…"
        case .delete: "Delete…"
        }
    }

    var progressTitle: String {
        switch self {
        case .boot, .coldBoot: "Booting…"
        case .shutDown: "Shutting down…"
        case .wipe: "Wiping…"
        case .delete: "Deleting…"
        }
    }

    var needsConfirmation: Bool { self == .wipe || self == .delete }

    /// What the confirmation dialog says is about to happen.
    func warning(for device: Device) -> String {
        let running = device.state == .shutdown ? "" : " It will be shut down first."
        switch self {
        case .wipe: return "All apps and data on “\(device.name)” will be erased.\(running) This cannot be undone."
        case .delete: return "“\(device.name)” will be deleted.\(running) This cannot be undone."
        case .boot, .coldBoot, .shutDown: return ""
        }
    }

    /// Physical Devices have no lifecycle actions.
    static func available(for device: Device) -> [DeviceAction] {
        guard device.kind != .physical else { return [] }
        let isShutdown = device.state == .shutdown
        var actions: [DeviceAction] = isShutdown ? [.boot] : [.shutDown]
        if device.kind == .emulator && isShutdown { actions.append(.coldBoot) }
        return actions + [.wipe, .delete]
    }
}
