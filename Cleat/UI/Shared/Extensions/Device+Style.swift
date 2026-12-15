import SwiftUI

/// How Devices are drawn (colors from `Palette`).
extension Device.Platform {
    var assetName: String {
        switch self {
        case .ios: "PlatformIOS"
        case .android: "PlatformAndroid"
        }
    }

    var tint: Color {
        switch self {
        case .ios: Palette.ios
        case .android: Palette.android
        }
    }
}

extension Device.Kind {
    var symbol: String {
        switch self {
        case .physical: "iphone"
        case .simulator, .emulator: "shippingbox"
        }
    }
}

extension Device.State {
    var tint: Color {
        switch self {
        case .booted, .connected: StateStyle.active
        case .booting, .shuttingDown, .unauthorized: StateStyle.pending
        case .shutdown, .offline, .unavailable: StateStyle.inactive
        }
    }
}
