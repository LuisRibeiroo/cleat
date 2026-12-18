import SwiftUI

extension View {
    /// Washes the background while the pointer is over the view, also while Cleat is not active.
    /// Apply it before the view's own background, so the wash sits over that color.
    func hoverHighlight(
        radius: CGFloat = Radius.control, wash: Color = Palette.accent.opacity(Tint.highlight)
    ) -> some View {
        modifier(HoverHighlight(radius: radius, wash: wash))
    }

    /// Makes the whole area of a row or card do its action. Buttons inside keep their own.
    func onRowTap(perform action: @escaping () -> Void) -> some View {
        contentShape(Rectangle()).onTapGesture(perform: action)
    }
}

private struct HoverHighlight: ViewModifier {
    let radius: CGFloat
    let wash: Color
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .background(isHovered ? wash : .clear, in: RoundedRectangle(cornerRadius: radius))
            .animation(Motion.hover, value: isHovered)
            .onAlwaysActiveHover { isHovered = $0 }
    }
}
