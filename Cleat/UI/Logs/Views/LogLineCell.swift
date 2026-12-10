import AppKit

/// One log line. Errors and warnings are marked by a symbol and weight, not color alone.
final class LogLineCell: NSTableCellView {
    static let rowHeight: CGFloat = 17
    private static let markerWidth: CGFloat = 16

    private let marker = NSImageView()
    private let label = NSTextField(labelWithString: "")

    init(identifier: NSUserInterfaceItemIdentifier) {
        super.init(frame: .zero)
        self.identifier = identifier
        label.lineBreakMode = .byTruncatingTail
        label.maximumNumberOfLines = 1
        addSubview(marker)
        addSubview(label)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    // Frames instead of constraints: the table reloads ten times a second while a Log
    // Source is busy, and Auto Layout was most of that cost.
    override func resizeSubviews(withOldSize oldSize: NSSize) {
        let height = bounds.height
        marker.frame = NSRect(x: 0, y: 0, width: Self.markerWidth, height: height)
        label.frame = NSRect(
            x: Self.markerWidth, y: 0, width: max(bounds.width - Self.markerWidth, 0), height: height)
    }

    func show(_ line: LogLine) {
        let size = NSFont.smallSystemFontSize
        let isError = line.level == .error
        label.stringValue = line.text
        label.toolTip = line.text
        label.font = .monospacedSystemFont(ofSize: size, weight: isError ? .bold : .regular)
        switch line.level {
        case .error: setMarker("xmark.octagon.fill", "Error", .systemRed)
        case .warning: setMarker("exclamationmark.triangle.fill", "Warning", .systemOrange)
        default: marker.image = nil
        }
        label.textColor = line.level == .debug ? .secondaryLabelColor : .labelColor
    }

    private func setMarker(_ symbol: String, _ description: String, _ color: NSColor) {
        marker.image = NSImage(systemSymbolName: symbol, accessibilityDescription: description)
        marker.contentTintColor = color
        marker.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 9, weight: .regular)
    }
}
