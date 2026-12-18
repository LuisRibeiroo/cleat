import SwiftUI

/// Semantic colors for states. Never the only carrier of meaning.
enum StateStyle {
    static let active = Palette.good
    static let pending = Palette.warn
    static let failed = Palette.bad
    static let inactive = Color.secondary
}

/// A state's two colors: what tints a surface, and what is written over that tint.
struct StatusTone: Equatable {
    let fill: Color
    let text: Color

    static let active = StatusTone(fill: StateStyle.active, text: Palette.goodText)
    static let pending = StatusTone(fill: StateStyle.pending, text: Palette.warnText)
    static let failed = StatusTone(fill: StateStyle.failed, text: Palette.badText)
    static let inactive = StatusTone(fill: StateStyle.inactive, text: StateStyle.inactive)
}

/// How strongly a color washes a surface.
enum Tint {
    static let row = 0.13
    static let band = 0.18
    static let highlight = 0.14
    /// How much a bordered button lightens (Dark) or darkens (Light) under the pointer.
    static let hoverLift = 0.08
    static let border = 0.6
    /// A picture behind a list, faint enough that the rows read over it.
    static let watermark = 0.1
    /// The tabs of the quick menu, washed over its petrol.
    static let tab = 0.05
    static let tabStroke = 0.35
    static let tabFailed = 0.24
    static let tabFailedActive = 0.45
    static let tabFailedStroke = 0.55
    static let tabButton = 0.18
}
