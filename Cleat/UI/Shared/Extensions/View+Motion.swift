import SwiftUI

extension View {
    /// Animates what moves, resizes or repeats when `value` changes. With Reduce Motion it
    /// changes at once. A change of color or opacity alone uses `.animation` with a fade token.
    func motion<Value: Equatable>(_ animation: Animation, value: Value) -> some View {
        modifier(MotionModifier(animation: animation, value: value))
    }

    /// Bounces the symbols inside once each time `value` changes: a result worth noticing, such
    /// as a reload that ended. Never with Reduce Motion.
    func feedbackBounce<Value: Equatable>(on value: Value) -> some View {
        modifier(FeedbackBounceModifier(value: value))
    }
}

private struct MotionModifier<Value: Equatable>: ViewModifier {
    let animation: Animation
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(Motion.resolve(animation, reduced: reduceMotion), value: value)
    }
}

private struct FeedbackBounceModifier<Value: Equatable>: ViewModifier {
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        // A value that never changes under Reduce Motion triggers nothing.
        content.symbolEffect(.bounce, options: .nonRepeating, value: reduceMotion ? nil : value)
    }
}
