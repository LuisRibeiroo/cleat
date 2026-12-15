/// How Devices are named in the UI (terms from CONTEXT.md).
extension Device.Platform {
    var title: String {
        switch self {
        case .ios: "iOS"
        case .android: "Android"
        }
    }
}

extension Device.Kind {
    var title: String {
        switch self {
        case .physical: "Physical Device"
        case .simulator: "Simulator"
        case .emulator: "Emulator"
        }
    }

    var pluralTitle: String { "\(title)s" }
}

extension Device.Connection {
    var title: String {
        switch self {
        case .usb: "USB"
        case .wifi: "Wi-Fi"
        }
    }
}

extension Device.State {
    var title: String {
        switch self {
        case .booted: "Booted"
        case .connected: "Connected"
        case .shutdown: "Shut down"
        case .booting: "Booting…"
        case .shuttingDown: "Shutting down…"
        case .unauthorized: "Unauthorized"
        case .offline: "Offline"
        case .unavailable: "Unavailable"
        }
    }

    /// Shape carries the state; color only repeats it.
    var symbol: String {
        switch self {
        case .booted, .connected: "circle.fill"
        case .shutdown: "circle"
        case .booting, .shuttingDown: "circle.dotted"
        case .unauthorized: "lock.circle.fill"
        case .offline, .unavailable: "exclamationmark.circle"
        }
    }

    var hint: String? {
        switch self {
        case .unauthorized: "Accept the debugging prompt on the phone."
        case .offline: "Reconnect the cable, or turn Wireless debugging off and on."
        case .unavailable: "Unlock the Device and keep it on the same network or cable."
        default: nil
        }
    }
}

extension DevicesViewModel.Filter {
    var title: String {
        switch self {
        case .all: "All"
        case .ios: Device.Platform.ios.title
        case .android: Device.Platform.android.title
        }
    }
}
