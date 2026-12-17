import SwiftUI

/// The sand with the Cleat of the app icon showing faintly through, behind the Devices.
struct LogoBackdropView: View {
    var body: some View {
        Image("CleatLogo")
            .resizable()
            .scaledToFit()
            .frame(maxWidth: LayoutSize.backdropLogo, maxHeight: LayoutSize.backdropLogo)
            .padding(Spacing.large)
            .opacity(Tint.watermark)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Palette.sand)
            .accessibilityHidden(true)
    }
}
