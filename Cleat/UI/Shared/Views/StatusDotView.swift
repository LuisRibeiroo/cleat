import SwiftUI

/// The dot of a state. It fades to the color of the next state, and while the state is pending it
/// breathes, so waiting reads as work in progress. With Reduce Motion it stays still.
struct StatusDotView: View {
    let tone: StatusTone
    let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDimmed = false

    private var isPulsing: Bool { tone == .pending && !reduceMotion }

    var body: some View {
        Circle().fill(tone.fill)
            .frame(width: size, height: size)
            .opacity(isDimmed ? Motion.dimmed : 1)
            .animation(Motion.state, value: tone)
            .onChange(of: isPulsing, initial: true) { _, pulsing in
                withAnimation(pulsing ? Motion.pulse : Motion.state) { isDimmed = pulsing }
            }
            .accessibilityHidden(true)
    }
}
