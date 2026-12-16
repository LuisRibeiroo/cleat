import SwiftUI

/// The floating Cleat: flat, holding on to a screen edge by its base. On hover the Cleat tilts
/// once and the USB cable it carries grows out toward the window. It is drawn for the right
/// edge and turned for the others.
struct QuickHandleView: View {
    let model: QuickAccessViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var wiggles = 0

    private var metrics: HandleMetrics { model.metrics }
    private var reach: CGFloat { model.isHovering ? metrics.cableReach : metrics.cableRest }

    /// Out: quick at first, then settling. Back: the same path, a little faster.
    private var cableAnimation: Animation {
        model.isHovering ? .easeOut(duration: 0.3) : .easeIn(duration: 0.22)
    }

    private struct Tilt {
        var degrees = 0.0
    }

    /// The turn that takes the right edge to `edge`, clockwise.
    private var turn: Angle {
        switch model.edge {
        case .right: .degrees(0)
        case .bottom: .degrees(90)
        case .left: .degrees(180)
        case .top: .degrees(-90)
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let isVertical = model.edge.isVertical
            drawing
                .frame(width: isVertical ? size.width : size.height, height: isVertical ? size.height : size.width)
                .rotationEffect(turn)
                .position(x: size.width / 2, y: size.height / 2)
        }
        .onChange(of: model.isHovering) { _, hovering in
            if hovering { wiggles += 1 }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Cleat quick actions")
        .accessibilityValue(model.status.title)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { model.isMenuOpen.toggle() }
    }

    /// The handle on the right edge, in the space across the edge the panel gives it.
    private var drawing: some View {
        ZStack(alignment: .trailing) {
            UsbCableView(metrics: metrics, reach: reach, showsPlug: model.isHovering, status: statusColor)
                .animation(reduceMotion ? nil : cableAnimation, value: model.isHovering)
            cleat
        }
        .shadow(color: .black.opacity(0.35), radius: 3, x: -1, y: 1.5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
    }

    /// The Cleat tilts about the middle of its base, the point where it holds on.
    private var cleat: some View {
        CleatHandleBodyView(metrics: metrics)
            .keyframeAnimator(initialValue: Tilt(), trigger: wiggles) { content, tilt in
                content.rotationEffect(.degrees(reduceMotion ? 0 : tilt.degrees), anchor: UnitPoint(x: 1, y: 0.5))
            } keyframes: { _ in
                KeyframeTrack(\.degrees) {
                    CubicKeyframe(-9, duration: 0.12)
                    CubicKeyframe(6, duration: 0.15)
                    CubicKeyframe(0, duration: 0.18)
                }
            }
    }

    private var statusColor: Color {
        switch model.status {
        // An update waiting is not a state of a Run: the dot stays as when idle.
        case .idle, .update: StateStyle.inactive
        case .starting: StateStyle.pending
        case .running: StateStyle.active
        case .failed: StateStyle.failed
        }
    }
}
