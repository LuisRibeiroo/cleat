import SwiftUI

/// One line of the preview. Errors and warnings carry a symbol too, not color alone.
struct QuickMenuLogLineView: View {
    let line: LogLine

    var body: some View {
        HStack(spacing: Spacing.tiny) {
            marker.frame(width: 12)
            Text(line.text)
                .font(.caption.monospaced())
                .fontWeight(line.level == .error ? .semibold : .regular)
                .foregroundStyle(line.level == .debug ? .secondary : .primary)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .frame(height: LayoutSize.logPreviewRow)
    }

    @ViewBuilder
    private var marker: some View {
        switch line.level {
        case .error:
            Image(systemName: "xmark.octagon.fill").foregroundStyle(StateStyle.failed).font(.caption2)
        case .warning:
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(StateStyle.pending).font(.caption2)
        default:
            Color.clear
        }
    }
}
