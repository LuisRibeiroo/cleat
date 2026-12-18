import SwiftUI

struct ComposerDeviceCardView: View {
    let device: Device
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.small) {
                PlatformTileView(platform: device.platform)
                VStack(alignment: .leading, spacing: 2) {
                    Text(device.name).fontWeight(.semibold).lineLimit(1)
                    HStack(spacing: Spacing.tiny) {
                        DeviceKindChipView(device: device, isCompact: true)
                        if let version = device.osVersion {
                            Text(version).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(Spacing.small + 2)
            .nauticalChoice(isSelected: isSelected, in: RoundedRectangle(cornerRadius: Radius.card))
        }
        .buttonStyle(.hoverPlain(in: RoundedRectangle(cornerRadius: Radius.card)))
        .help(device.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
