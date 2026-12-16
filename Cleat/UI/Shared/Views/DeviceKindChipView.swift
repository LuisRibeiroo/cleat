import SwiftUI

/// What kind of Device it is, inline with its name: Simulator, Emulator or Physical with its
/// Connection.
struct DeviceKindChipView: View {
    let device: Device
    /// A Physical Device says only its Connection, where room is short.
    var isCompact = false

    var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: symbol)
        }
        .font(.caption2.weight(.medium))
        .foregroundStyle(device.kind == .physical ? Palette.accent : .secondary)
        .padding(.horizontal, Spacing.small - 1)
        .padding(.vertical, 2)
        .background {
            if device.kind == .physical {
                Capsule().fill(Palette.accent.opacity(0.12))
            } else {
                Capsule().strokeBorder(.tertiary)
            }
        }
        .fixedSize()
    }

    private var title: String {
        switch device.kind {
        case .physical: device.connection.map { isCompact ? $0.title : "Physical · \($0.title)" } ?? "Physical"
        case .simulator, .emulator: device.kind.title
        }
    }

    private var symbol: String {
        guard device.kind == .physical, let connection = device.connection else { return device.kind.symbol }
        return connection == .wifi ? "wifi" : "cable.connector"
    }
}
