import SwiftUI

/// Semantic colors for states. Never the only carrier of meaning.
enum StateStyle {
    static let active = Palette.good
    static let pending = Palette.warn
    static let failed = Palette.bad
    static let inactive = Color.secondary
}
