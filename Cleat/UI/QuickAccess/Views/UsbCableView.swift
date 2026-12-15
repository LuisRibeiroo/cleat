import SwiftUI

/// The USB cable that leaves a Cleat on the right edge, with the status dot on its tip. It lies
/// behind the Cleat, with `reach` showing past its inner face; at the full reach the plug is out,
/// ready to be pulled toward the window.
struct UsbCableView: View {
    let metrics: HandleMetrics
    let reach: CGFloat
    let showsPlug: Bool
    let status: Color

    var body: some View {
        // The tip is first: the cable runs to the left.
        HStack(spacing: 0) {
            plug
            dot
            Capsule().fill(Palette.cable).frame(height: metrics.cableThickness)
        }
        // Past the tip there is room for the dot's ring and the shadow.
        .padding(.leading, metrics.tipMargin)
        .frame(width: metrics.depth / 2 + reach)
        // It starts at the middle of the Cleat, behind it, so nothing shows past its base.
        .padding(.trailing, metrics.depth / 2)
        .accessibilityHidden(true)
    }

    private var dot: some View {
        Circle()
            .fill(status)
            .overlay(Circle().stroke(Palette.handleOutline, lineWidth: max(1.5, 2 * metrics.scale)))
            .frame(width: metrics.dot, height: metrics.dot)
    }

    /// The plug slides out of the dot as the cable runs out, and back into it.
    private var plug: some View {
        UsbCPlugView(metrics: metrics)
            .frame(width: metrics.plugLength, alignment: .trailing)
            .frame(width: showsPlug ? metrics.plugLength : 0, alignment: .trailing)
            .clipped()
    }
}
