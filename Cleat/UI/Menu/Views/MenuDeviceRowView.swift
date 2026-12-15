import SwiftUI

/// A Device of the popover: its platform, kind and state, and Shut Down or Boot.
struct MenuDeviceRowView: View {
    let device: Device
    let model: MenuViewModel

    var body: some View {
        HStack(spacing: Spacing.medium - 2) {
            PlatformTileView(platform: device.platform, size: LayoutSize.menuDeviceTile)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: Spacing.small - 2) {
                    Text(device.name).fontWeight(.semibold).lineLimit(1)
                    DeviceKindChipView(device: device)
                }
                if let progress = model.progress(for: device) {
                    Text(progress).font(.caption).foregroundStyle(StateStyle.pending)
                } else {
                    Text([device.osVersion, device.state.title].compactMap { $0 }.joined(separator: " · "))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: Spacing.small)
            action
        }
        .padding(.horizontal, Spacing.medium + Spacing.tiny)
        .padding(.vertical, Spacing.tiny + 1)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var action: some View {
        let isBusy = model.progress(for: device) != nil
        if DeviceAction.available(for: device).contains(.shutDown) {
            Button("Shut Down", systemImage: "stop.fill") { Task { await model.perform(.shutDown, on: device) } }
                .buttonStyle(.bordered).controlSize(.small).disabled(isBusy)
        } else if DeviceAction.available(for: device).contains(.boot) {
            Button("Boot", systemImage: "power") { Task { await model.perform(.boot, on: device) } }
                .buttonStyle(.bordered).controlSize(.small).disabled(isBusy)
        }
        // A Physical Device is not ours to shut down.
    }
}
