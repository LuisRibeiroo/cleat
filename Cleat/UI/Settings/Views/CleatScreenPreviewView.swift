import SwiftUI

/// A screen with the floating Cleat on its edge, at the chosen size, or without it when off.
struct CleatScreenPreviewView: View {
    let visibility: QuickAccessVisibility
    let size: HandleSize

    var body: some View {
        ZStack(alignment: .trailing) {
            Palette.desktop
            window
            if visibility != .off { cleat }
        }
        .frame(height: LayoutSize.screenPreviewHeight)
        .clipShape(RoundedRectangle(cornerRadius: Radius.card))
        .overlay(RoundedRectangle(cornerRadius: Radius.card).stroke(Palette.line))
        .accessibilityElement()
        .accessibilityLabel(visibility == .off ? "The floating Cleat is off" : "Floating Cleat, \(size.title)")
    }

    private var window: some View {
        RoundedRectangle(cornerRadius: Radius.control)
            .fill(Palette.sand)
            .padding(.vertical, Spacing.large)
            .padding(.leading, Spacing.large * 2)
            .padding(.trailing, LayoutSize.screenPreviewHeight / 2 + Spacing.large)
    }

    /// The glyph turned a quarter, so its base sits against the edge, with its cable.
    private var cleat: some View {
        let length = LayoutSize.previewCleat * size.scale
        let depth = length * CleatGlyph.height / CleatGlyph.width
        return HStack(spacing: 0) {
            Circle().fill(Palette.cable).frame(width: Spacing.small, height: Spacing.small)
            Capsule().fill(Palette.cable).frame(width: Spacing.large, height: Spacing.tiny - 1)
            CleatGlyphView()
                .foregroundStyle(Palette.handleOutline)
                .frame(width: length, height: depth)
                .rotationEffect(.degrees(-90))
                .frame(width: depth, height: length)
        }
    }
}
