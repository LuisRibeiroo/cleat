import SwiftUI

/// A button that answers the pointer. It wraps a native style, so the look stays the system's:
/// bordered buttons get lighter in Dark and darker in Light; borderless and plain ones, which
/// have no bezel to change, get the accent wash. A disabled button does not answer.
struct HoverButtonStyle: PrimitiveButtonStyle {
    enum Kind { case bordered, prominent, borderless, plain, automatic }

    let kind: Kind
    var shape = AnyShape(RoundedRectangle(cornerRadius: Radius.control))

    func makeBody(configuration: Configuration) -> some View {
        HoverButtonBody(kind: kind, shape: shape, configuration: configuration)
    }
}

extension PrimitiveButtonStyle where Self == HoverButtonStyle {
    /// `.bordered`, answering the pointer.
    static var hoverBordered: HoverButtonStyle { HoverButtonStyle(kind: .bordered) }
    /// `.borderedProminent`, answering the pointer.
    static var hoverProminent: HoverButtonStyle { HoverButtonStyle(kind: .prominent) }
    /// `.borderless`, answering the pointer.
    static var hoverBorderless: HoverButtonStyle { HoverButtonStyle(kind: .borderless, shape: AnyShape(RoundedRectangle(cornerRadius: Radius.tile))) }
    /// The style the button would have by its place, answering the pointer. For a container.
    static var hoverAutomatic: HoverButtonStyle { HoverButtonStyle(kind: .automatic) }

    /// `.plain`, washing `shape` under the pointer. For a button the caller draws as a card, chip
    /// or row.
    static func hoverPlain(in shape: some Shape = RoundedRectangle(cornerRadius: Radius.control)) -> HoverButtonStyle {
        HoverButtonStyle(kind: .plain, shape: AnyShape(shape))
    }
}

private struct HoverButtonBody: View {
    let kind: HoverButtonStyle.Kind
    let shape: AnyShape
    let configuration: PrimitiveButtonStyleConfiguration
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false

    private var isAnswering: Bool { isHovered && isEnabled }

    var body: some View {
        styled
            .animation(Motion.hover, value: isAnswering)
            .onAlwaysActiveHover { isHovered = $0 }
    }

    @ViewBuilder
    private var styled: some View {
        switch kind {
        case .bordered: Button(configuration).buttonStyle(.bordered).brightness(lift)
        case .prominent: Button(configuration).buttonStyle(.borderedProminent).brightness(lift)
        case .borderless: Button(configuration).buttonStyle(.borderless).overlay { wash }
        case .plain: Button(configuration).buttonStyle(.plain).overlay { wash }
        case .automatic: Button(configuration).buttonStyle(.automatic).brightness(lift)
        }
    }

    private var lift: Double {
        guard isAnswering else { return 0 }
        return colorScheme == .dark ? Tint.hoverLift : -Tint.hoverLift
    }

    private var wash: some View {
        shape.fill(Palette.accent.opacity(Tint.highlight)).opacity(isAnswering ? 1 : 0).allowsHitTesting(false)
    }
}
