import SwiftUI

/// This app's version beside its name, with a dot when a newer one is available.
struct MenuVersionBadgeView: View {
    let version: String
    let hasUpdate: Bool

    var body: some View {
        HStack(spacing: Spacing.tiny) {
            Text("v\(version)").font(.caption2.weight(.medium)).foregroundStyle(Palette.onPetrol)
            if hasUpdate {
                Circle().fill(Palette.handleRope)
                    .frame(width: LayoutSize.menuVersionDot, height: LayoutSize.menuVersionDot)
            }
        }
        .padding(.horizontal, Spacing.small - 2)
        .padding(.vertical, 2)
        .background(Palette.petrolRaised, in: Capsule())
        .accessibilityElement()
        .accessibilityLabel(hasUpdate ? "Version \(version), an update is available" : "Version \(version)")
    }
}
