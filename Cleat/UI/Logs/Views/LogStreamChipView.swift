import SwiftUI

/// One Log Stream of a Device: live or stopped, and closing it.
struct LogStreamChipView: View {
    let stream: LogStream
    let isSelected: Bool
    let canClose: Bool
    let select: () -> Void
    let close: () -> Void

    var body: some View {
        HStack(spacing: Spacing.small) {
            Button(action: select) { title }
                .buttonStyle(.hoverPlain(in: Capsule()))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            if canClose {
                Button("Close", systemImage: "xmark", action: close)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.hoverBorderless)
                    .help(closeTitle)
            }
        }
        .padding(.horizontal, Spacing.small + 2)
        .padding(.vertical, Spacing.tiny + 1)
        .nauticalChoice(isSelected: isSelected, in: Capsule())
        .contextMenu { Button(closeTitle, action: close) }
        .help(stream.title)
    }

    private var title: some View {
        HStack(spacing: Spacing.tiny) {
            Image(systemName: stream.isStopped ? "stop.circle" : "circle.fill")
                .foregroundStyle(stream.isStopped ? StateStyle.inactive : StateStyle.active)
                .accessibilityHidden(true)
            Text(stream.name).fontWeight(isSelected ? .semibold : .regular).lineLimit(1)
            if stream.isStopped {
                // The start time tells apart the Log Streams a restart left behind.
                Text("Stopped · \(stream.startedAt.formatted(date: .omitted, time: .shortened))")
                    .foregroundStyle(.secondary)
            }
        }
        .font(.caption)
        .contentShape(Rectangle())
    }

    private var closeTitle: String {
        stream.isStopped ? "Close this Log Stream" : "Stop and close this Log Stream"
    }
}
