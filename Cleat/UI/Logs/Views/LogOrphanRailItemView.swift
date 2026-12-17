import SwiftUI

/// The rail entry for Device logs, other apps and removed Projects.
struct LogOrphanRailItemView: View {
    let isLive: Bool

    var body: some View {
        Image(systemName: "iphone")
            .font(.title3)
            .foregroundStyle(.secondary)
            .frame(width: LayoutSize.railIcon, height: LayoutSize.railIcon)
            .background(Palette.field, in: RoundedRectangle(cornerRadius: LayoutSize.railIcon * Radius.appIconRatio))
            .overlay(alignment: .topTrailing) {
                if isLive {
                    Circle().fill(StateStyle.active)
                        .frame(width: LayoutSize.statusDot, height: LayoutSize.statusDot)
                }
            }
            .padding(.vertical, Spacing.tiny)
            .frame(maxWidth: .infinity)
            .help("Without a Project")
            .accessibilityElement()
            .accessibilityLabel(isLive ? "Without a Project, live" : "Without a Project")
    }
}
