import AppKit

/// Sizes of log lines at one font size. The font is monospaced, so the height of a wrapped
/// line is arithmetic: the table asks for every row, and laying out text would be too slow.
@MainActor
struct LogLineMetrics {
    /// What an `NSTextField` label keeps free on its two sides, plus a point for rounding.
    private static let labelInset: CGFloat = 5
    private static let rowPadding: CGFloat = 3

    let display: LogDisplay
    let regular: NSFont
    let bold: NSFont
    let lineHeight: CGFloat
    private let advance: CGFloat
    /// Measures the lines that arithmetic cannot: tabs and non-ASCII characters.
    private let measurer = NSTextFieldCell(textCell: "")

    var markerWidth: CGFloat { regular.pointSize + Self.labelInset }
    var rowHeight: CGFloat { lineHeight + Self.rowPadding }

    init(display: LogDisplay) {
        self.display = display
        let size = CGFloat(display.fontSize)
        regular = .monospacedSystemFont(ofSize: size, weight: .regular)
        bold = .monospacedSystemFont(ofSize: size, weight: .bold)
        lineHeight = ceil(NSLayoutManager().defaultLineHeight(for: regular))
        advance = String(repeating: "0", count: 100).size(withAttributes: [.font: regular]).width / 100
        measurer.wraps = true
        measurer.lineBreakMode = .byCharWrapping
    }

    /// The characters that fit on one row of a line `width` wide, marker included.
    func columns(in width: CGFloat) -> Int {
        max(Int((width - markerWidth - Self.labelInset) / advance), 1)
    }

    /// The label's width, a whole number of characters so it wraps where `height` expects.
    func textWidth(in width: CGFloat) -> CGFloat {
        guard display.wrapsLines else { return max(width - markerWidth, 0) }
        return CGFloat(columns(in: width)) * advance + Self.labelInset
    }

    func height(of line: LogLine, in width: CGFloat) -> CGFloat {
        guard display.wrapsLines else { return rowHeight }
        if line.text.utf8.allSatisfy({ $0 >= 0x20 && $0 < 0x7F }) {
            let columns = columns(in: width)
            let rows = max((line.text.utf8.count + columns - 1) / columns, 1)
            return CGFloat(rows) * lineHeight + Self.rowPadding
        }
        measurer.font = line.level == .error ? bold : regular
        measurer.stringValue = line.text
        let bounds = NSRect(x: 0, y: 0, width: textWidth(in: width), height: .greatestFiniteMagnitude)
        return max(ceil(measurer.cellSize(forBounds: bounds).height), lineHeight) + Self.rowPadding
    }
}
