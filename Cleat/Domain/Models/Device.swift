/// One thing the user can pick as a target, as seen by one tool through one Connection
/// (see CONTEXT.md). The same handset over USB and over Wi-Fi is two Devices.
struct Device: Identifiable, Codable, Hashable, Sendable {
    enum Platform: String, Codable, CaseIterable, Sendable {
        case ios, android
    }

    enum Kind: String, Codable, CaseIterable, Sendable {
        case physical, simulator, emulator
    }

    enum Connection: String, Codable, Sendable {
        case usb, wifi
    }

    enum State: String, Codable, Sendable {
        /// A running Virtual Device.
        case booted
        /// A Physical Device ready for use.
        case connected
        case shutdown
        case booting
        case shuttingDown
        case unauthorized
        case offline
        case unavailable
    }

    var id: String
    /// UDID or `adb` serial. `nil` for an Emulator that is not running.
    var toolID: String?
    var name: String
    var platform: Platform
    var kind: Kind
    var connection: Connection?
    var state: State
    var osVersion: String?
    var avdName: String?

    /// What "Copy ID" puts on the clipboard.
    var copyableID: String { toolID ?? avdName ?? id }

    var isReady: Bool { state == .booted || state == .connected }
}
