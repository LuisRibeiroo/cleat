import AppKit

extension NSImage {
    /// The menu bar glyph, followed by an SF Symbol when there is a state to show. One template
    /// image, because a menu bar label does not lay out several.
    static func menuBarIcon(badge: String?) -> NSImage {
        guard let glyph = NSImage(named: "MenuBarIcon") else {
            assertionFailure("MenuBarIcon is missing from the asset catalog")
            return NSImage(systemSymbolName: "square.stack.3d.up", accessibilityDescription: nil) ?? NSImage()
        }
        let configuration = NSImage.SymbolConfiguration(pointSize: LayoutSize.menuBarBadge, weight: .bold)
        guard let badge,
              let symbol = NSImage(systemSymbolName: badge, accessibilityDescription: nil)?
                .withSymbolConfiguration(configuration)
        else { return glyph }
        let glyphSize = glyph.size
        let symbolSize = symbol.size
        let size = NSSize(
            width: glyphSize.width + Spacing.tiny / 2 + symbolSize.width,
            height: max(glyphSize.height, symbolSize.height))
        let image = NSImage(size: size, flipped: false) { bounds in
            glyph.draw(in: NSRect(
                x: 0, y: (bounds.height - glyphSize.height) / 2,
                width: glyphSize.width, height: glyphSize.height))
            symbol.draw(in: NSRect(
                x: bounds.width - symbolSize.width, y: 0,
                width: symbolSize.width, height: symbolSize.height))
            return true
        }
        image.isTemplate = true
        return image
    }
}
