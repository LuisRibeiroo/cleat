import AppKit
import SwiftUI

/// One log line. Errors and warnings are marked by a symbol and weight, not color alone.
final class LogLineCell: NSTableCellView {
    private let marker = NSImageView()
    private let label = NSTextField(labelWithString: "")
    private var level: LogLevel?
    private var metrics: LogLineMetrics?

    init(identifier: NSUserInterfaceItemIdentifier) {
        super.init(frame: .zero)
        self.identifier = identifier
        wantsLayer = true
        addSubview(marker)
        addSubview(label)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    // Frames instead of constraints: the table reloads ten times a second while a Log
    // Source is busy, and Auto Layout was most of that cost.
    override func resizeSubviews(withOldSize oldSize: NSSize) {
        layoutContent()
    }

    /// The marker stays beside the first row of a wrapped line.
    private func layoutContent() {
        guard let metrics else { return }
        let height = bounds.height
        marker.frame = NSRect(
            x: 0, y: height - metrics.rowHeight, width: metrics.markerWidth, height: metrics.rowHeight)
        label.frame = NSRect(
            x: metrics.markerWidth, y: 0, width: metrics.textWidth(in: bounds.width), height: height)
    }

    func show(_ line: LogLine, metrics: LogLineMetrics) {
        self.metrics = metrics
        let wraps = metrics.display.wrapsLines
        label.usesSingleLineMode = !wraps
        label.cell?.wraps = wraps
        label.maximumNumberOfLines = wraps ? 0 : 1
        label.lineBreakMode = wraps ? .byCharWrapping : .byTruncatingTail
        let isError = line.level == .error
        level = line.level
        applyBackground()
        label.stringValue = line.text
        label.toolTip = line.text
        label.font = isError ? metrics.bold : metrics.regular
        switch line.level {
        case .error: setMarker("xmark.octagon.fill", "Error", NSColor(StateStyle.failed))
        case .warning: setMarker("exclamationmark.triangle.fill", "Warning", NSColor(StateStyle.pending))
        default: marker.image = nil
        }
        label.textColor = line.level == .debug ? .secondaryLabelColor : .labelColor
        layoutContent()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyBackground()
    }

    /// A faint wash on errors and warnings, so they stand out while scanning.
    private func applyBackground() {
        let tint: Color? = switch level {
        case .error: StateStyle.failed
        case .warning: StateStyle.pending
        default: nil
        }
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = tint.map { NSColor($0).withAlphaComponent(0.1).cgColor }
        }
    }

    private func setMarker(_ symbol: String, _ description: String, _ color: NSColor) {
        marker.image = NSImage(systemSymbolName: symbol, accessibilityDescription: description)
        marker.contentTintColor = color
        let size = (metrics?.regular.pointSize ?? 0) - 2
        marker.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: size, weight: .regular)
    }
}
