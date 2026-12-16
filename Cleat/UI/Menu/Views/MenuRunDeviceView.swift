import SwiftUI

/// The Device a Run is on, under its title.
struct MenuRunDeviceView: View {
    let device: Device

    var body: some View {
        HStack(spacing: Spacing.small - 2) {
            PlatformTileView(platform: device.platform, size: LayoutSize.menuRunTile)
            Text(device.runLine).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
    }
}
