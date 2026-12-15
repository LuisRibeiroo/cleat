import SwiftUI

extension View {
    /// A list or form over the sand, instead of the system's gray.
    func nauticalList() -> some View {
        scrollContentBackground(.hidden).background(Palette.sand)
    }

    /// Any content over the sand.
    func nauticalSurface() -> some View {
        background(Palette.sand)
    }

    /// A rounded paper card with a hairline, for the grouped items of a pane.
    func nauticalCard(radius: CGFloat = Radius.card) -> some View {
        background(Palette.paper, in: RoundedRectangle(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).stroke(Palette.line))
    }

    /// A text field or menu in the trailing slot of a `PaneRowView`.
    func paneControl() -> some View {
        labelsHidden().frame(maxWidth: LayoutSize.paneFieldWidth)
    }
}
