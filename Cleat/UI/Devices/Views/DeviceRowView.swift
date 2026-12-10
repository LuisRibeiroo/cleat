import SwiftUI

struct DeviceRowView: View {
    let device: Device

    var body: some View {
        HStack(spacing: Spacing.small) {
            Image(systemName: device.state.symbol)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(device.name)
                Text(details).font(.caption).foregroundStyle(.secondary)
                if let hint = device.state.hint {
                    Text(hint).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .accessibilityElement(children: .combine)
    }

    private var details: String {
        [device.osVersion, device.kind.title, device.connection?.title, device.state.title]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    private var tint: Color {
        switch device.state {
        case .booted, .connected: StateStyle.active
        case .booting, .shuttingDown, .unauthorized: StateStyle.pending
        case .shutdown, .offline, .unavailable: StateStyle.inactive
        }
    }
}
