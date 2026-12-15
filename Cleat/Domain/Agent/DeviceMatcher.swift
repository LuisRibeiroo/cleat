import Foundation

/// Finds the Device a `--device` option names, and says what stands between it and a Run.
enum DeviceMatcher {
    /// What to do about a Device that cannot take a Run yet.
    enum Readiness: Equatable {
        case ready
        /// A Virtual Device that is off or starting: `--boot` brings it up.
        case needsBoot
        /// A Physical Device only the user can bring back: unlock, trust, or enable debugging.
        case needsUser(String)
    }

    /// `query` is an id, a name, or `last`. `last` is the Device remembered for the Run Configuration.
    static func resolve(_ devices: [Device], query: String, last: Device.ID?) -> Result<Device, AgentError> {
        let wanted = query.trimmingCharacters(in: .whitespaces)
        if wanted.lowercased() == "last" {
            guard let last, let device = devices.first(where: { $0.id == last }) else {
                return .failure(.usage(
                    "No Device was used for this Run Configuration yet, or it is not listed now. \(list(devices))",
                    next: "cleat devices"))
            }
            return .success(device)
        }
        if let device = devices.first(where: { $0.id == wanted || $0.toolID == wanted }) { return .success(device) }
        let named = devices.filter { $0.name.caseInsensitiveCompare(wanted) == .orderedSame }
        if named.count == 1, let device = named.first { return .success(device) }
        let partial = devices.filter { $0.name.localizedCaseInsensitiveContains(wanted) }
        if named.isEmpty, partial.count == 1, let device = partial.first { return .success(device) }
        let candidates = named.isEmpty ? (partial.isEmpty ? devices : partial) : named
        let reason = candidates.count == devices.count && partial.isEmpty && named.isEmpty
            ? "No Device matches “\(wanted)”." : "“\(wanted)” matches more than one Device: pass its id."
        return .failure(.usage("\(reason) \(list(candidates))", next: "cleat devices"))
    }

    static func readiness(of device: Device) -> Readiness {
        if device.isReady { return .ready }
        if device.kind != .physical { return .needsBoot }
        switch device.state {
        case .unauthorized: return .needsUser("Unlock “\(device.name)” and accept the trust or USB debugging prompt.")
        case .offline: return .needsUser("“\(device.name)” is offline. Connect it, unlock it, and turn on Developer Mode or USB debugging.")
        default: return .needsUser("“\(device.name)” is not available. Connect and unlock it.")
        }
    }

    /// The ready Devices a Run Configuration can use, as a line for an error.
    static func list(_ devices: [Device]) -> String {
        devices.isEmpty ? "No Device is listed." : "Devices: " + devices.map { "\($0.name) (\($0.id))" }.joined(separator: ", ") + "."
    }
}
