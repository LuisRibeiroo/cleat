import SwiftUI

/// The platform of a Device, drawn the same size and weight for iOS and Android.
struct PlatformTileView: View {
    let platform: Device.Platform
    var size: CGFloat = LayoutSize.deviceTile

    var body: some View {
        RoundedRectangle(cornerRadius: size * Radius.platformTileRatio)
            .fill(platform.tint.opacity(0.14))
            .overlay(RoundedRectangle(cornerRadius: size * Radius.platformTileRatio)
                .stroke(platform.tint.opacity(0.3)))
            .overlay {
                Image(platform.assetName)
                    .resizable().scaledToFit()
                    .frame(width: size * 0.6, height: size * 0.6)
                    .foregroundStyle(platform.tint)
            }
            .frame(width: size, height: size)
            .accessibilityElement()
            .accessibilityLabel(platform.title)
    }
}
