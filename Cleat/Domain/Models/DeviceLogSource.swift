/// What a Log Stream without a Run reads.
enum DeviceLogSource: Hashable, Sendable {
    /// Everything the Device logs (US-032).
    case wholeDevice
    /// One app, by bundle ID or package name (US-031).
    case app(id: String, name: String)
    /// A Flutter Project's app, through `flutter logs`.
    case flutter(Project)

    var title: String {
        switch self {
        case .wholeDevice: "Device logs"
        case let .app(_, name): name
        case let .flutter(project): project.name
        }
    }

    /// Physical iPhones give neither their whole log nor that of a running app (ADR-0002).
    func isAvailable(on device: Device) -> Bool {
        guard device.isReady, device.platform == .ios, device.kind == .physical else { return device.isReady }
        return self != .wholeDevice
    }
}
