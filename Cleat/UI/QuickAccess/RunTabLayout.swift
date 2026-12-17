import CoreGraphics

/// Where the tabs of the quick menu sit: a few share its width, more keep their size and scroll.
struct RunTabLayout: Equatable {
    let count: Int
    var width: CGFloat = LayoutSize.quickMenuWidth

    var tabWidth: CGFloat {
        guard count > 0, count <= LayoutSize.quickMenuTabsShown else { return LayoutSize.quickMenuTabWidth }
        let gaps = CGFloat(count - 1) * LayoutSize.quickMenuTabGap
        return (width - 2 * LayoutSize.quickMenuTabPadding - gaps) / CGFloat(count)
    }

    /// How far one press of a scroll button goes: one tab.
    var step: CGFloat { tabWidth + LayoutSize.quickMenuTabGap }

    var maxOffset: CGFloat {
        let content = CGFloat(count) * step - LayoutSize.quickMenuTabGap + 2 * LayoutSize.quickMenuTabPadding
        return max(0, content - width)
    }

    /// The offset that shows the whole tab, clear of the scroll buttons, moving as little as
    /// possible from `offset`.
    func offset(revealing index: Int, from offset: CGFloat) -> CGFloat {
        let start = LayoutSize.quickMenuTabPadding + CGFloat(index) * step
        let cover = LayoutSize.quickMenuTabScroll + Spacing.small
        let revealed = min(max(offset, start + tabWidth + cover - width), start - cover)
        return min(max(revealed, 0), maxOffset)
    }

    func canScrollBack(from offset: CGFloat) -> Bool { offset > 0.5 }
    func canScrollForward(from offset: CGFloat) -> Bool { offset < maxOffset - 0.5 }

    /// Whether the middle of a tab is past the leading edge of the strip.
    func isBehind(_ index: Int, offset: CGFloat) -> Bool {
        middle(of: index) < offset
    }

    /// Whether it is past the trailing edge, or under the scroll button there.
    func isAhead(_ index: Int, offset: CGFloat) -> Bool {
        let covered = canScrollForward(from: offset) ? LayoutSize.quickMenuTabScroll : 0
        return middle(of: index) > offset + width - covered
    }

    private func middle(of index: Int) -> CGFloat {
        LayoutSize.quickMenuTabPadding + CGFloat(index) * step + tabWidth / 2
    }
}
