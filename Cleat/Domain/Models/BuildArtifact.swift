import Foundation

/// A build the user wants to install (US-013, US-014).
struct BuildArtifact: Equatable, Sendable {
    enum Kind: String, Sendable {
        case apk, aab, ipa
        case simulatorApp, deviceApp
    }

    var path: String
    var kind: Kind

    var name: String { (path as NSString).lastPathComponent }

    /// Only Devices that can take this file.
    func supports(_ device: Device) -> Bool {
        guard device.isReady else { return false }
        return switch kind {
        case .apk, .aab: device.platform == .android
        case .simulatorApp: device.kind == .simulator
        case .ipa, .deviceApp: device.platform == .ios && device.kind == .physical
        }
    }
}

struct InstalledApp: Identifiable, Hashable, Sendable {
    var id: String
    var name: String
}
