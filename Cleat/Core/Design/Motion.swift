import SwiftUI

/// Motion tokens (docs/design-system.md, Motion). Views never write a duration or a curve.
///
/// A fade only changes color or opacity, so it plays also with Reduce Motion. What moves, resizes
/// or repeats goes through `View.motion(_:value:)` or `resolve`, which drop it under Reduce Motion.
enum Motion {
    // Fades

    /// The pointer entering or leaving: a wash, a hint.
    static let hover = Animation.easeOut(duration: 0.15)
    /// Something changing in place: a state, a selection, a tint.
    static let state = Animation.easeInOut(duration: 0.25)

    // Movement

    /// A section of the popover opening or closing.
    static let expand = Animation.easeInOut(duration: 0.2)
    /// An item entering or leaving a list, and the ones around it making room.
    static let list = Animation.snappy(duration: 0.28)
    /// The cable of the floating Cleat growing out toward the window: quick at first, then settling.
    static let cableOut = Animation.easeOut(duration: 0.3)
    /// The same path back, a little faster.
    static let cableIn = Animation.easeIn(duration: 0.22)
    /// One breath of something that is waiting, repeated until it stops.
    static let pulse = Animation.easeInOut(duration: 0.9).repeatForever(autoreverses: true)

    // Shapes of change

    /// An item entering or leaving a list: it fades and settles from a little smaller.
    static var item: AnyTransition { .scale(scale: 0.96).combined(with: .opacity) }
    /// A notice entering or leaving the top of a pane.
    static var banner: AnyTransition { .move(edge: .top).combined(with: .opacity) }
    /// How faint a waiting dot gets at the bottom of a breath.
    static let dimmed = 0.35

    /// `animation`, or none when the person asked for less motion.
    static func resolve(_ animation: Animation, reduced: Bool) -> Animation? {
        reduced ? nil : animation
    }
}
