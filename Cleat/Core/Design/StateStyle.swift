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
    static let border = 0.6
    /// A picture behind a list, faint enough that the rows read over it.
    static let watermark = 0.1
}
