import SwiftUI

extension View {
    /// A list or form over the sand, instead of the system's gray.
    func nauticalList() -> some View {
        scrollContentBackground(.hidden).background(Palette.sand)
    }

    /// The petrol sidebar of the window and of Settings.
    func nauticalSidebar(width: CGFloat = LayoutSize.sidebarWidth) -> some View {
        scrollContentBackground(.hidden)
            .background(Palette.petrol)
            // Icons take the tint; over the petrol that is the light ink.
            .tint(Palette.onPetrol)
            .navigationSplitViewColumnWidth(width)
    }

    /// A row of that sidebar, washed while it is the selected one.
    func nauticalSidebarRow(isSelected: Bool) -> some View {
        listRowBackground(
            RoundedRectangle(cornerRadius: Radius.control)
                .fill(isSelected ? Palette.onPetrolSelection : .clear)
                .padding(.horizontal, Spacing.small)
                .animation(Motion.state, value: isSelected))
    }

    /// One choice among a few: washed and outlined in the accent while it is the one picked.
    func nauticalChoice(isSelected: Bool, in shape: some InsettableShape, fill: Color = Palette.field) -> some View {
        background(isSelected ? Palette.accent.opacity(Tint.highlight) : fill, in: shape)
            .overlay(shape.strokeBorder(isSelected ? Palette.accent : Palette.line))
            .animation(Motion.state, value: isSelected)
            .contentShape(shape)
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
