import SwiftUI

/// Scrolls the tabs one step, over a fade at that side. A dot says a failed Run is out of view
/// that way.
struct QuickMenuTabScrollView: View {
    let forward: Bool
    let hidesFailure: Bool
    let action: () -> Void

    var body: some View {
        QuickMenuTabButtonView(
            title: forward ? "Next Runs" : "Previous Runs",
            systemImage: forward ? "chevron.right" : "chevron.left",
            size: LayoutSize.quickMenuTabScroll, fill: Palette.petrolRaised, action: action)
            .overlay(alignment: .topTrailing) {
                if hidesFailure {
                    Circle().fill(StateStyle.failed)
                        .stroke(Palette.onTile, lineWidth: LayoutSize.quickMenuTabDotRing)
                        .frame(width: LayoutSize.statusDot, height: LayoutSize.statusDot)
                }
            }
            .accessibilityValue(hidesFailure ? "A failed Run is out of view" : "")
            .padding(.horizontal, Spacing.tiny)
            .frame(
                width: LayoutSize.quickMenuTabFade, height: LayoutSize.quickMenuTabHeight,
                alignment: forward ? .trailing : .leading)
            .background(LinearGradient(
                stops: [.init(color: Palette.petrol.opacity(0), location: 0), .init(color: Palette.petrol, location: 0.75)],
                startPoint: forward ? .leading : .trailing, endPoint: forward ? .trailing : .leading))
    }
}
