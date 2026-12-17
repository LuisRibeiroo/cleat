import AppKit
import SwiftUI

/// The background of one log line: washed while the pointer is over it, under the selection
/// and the tint of errors and warnings.
final class LogRowView: NSTableRowView {
    var isHovered = false {
        didSet { if isHovered != oldValue { needsDisplay = true } }
    }

    override func drawBackground(in dirtyRect: NSRect) {
        super.drawBackground(in: dirtyRect)
        guard isHovered else { return }
        NSColor(Palette.accent).withAlphaComponent(Tint.highlight).setFill()
        bounds.fill(using: .sourceOver)
    }
}
