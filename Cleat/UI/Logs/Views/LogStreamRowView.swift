import SwiftUI

struct LogStreamRowView: View {
    let stream: LogStream
    let close: () -> Void

    var body: some View {
        HStack(spacing: Spacing.small) {
            Image(systemName: stream.isStopped ? "stop.circle" : "dot.radiowaves.left.and.right")
                .foregroundStyle(stream.isStopped ? StateStyle.inactive : StateStyle.active)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(stream.title).lineLimit(1)
                Text(stream.isStopped ? "Stopped · \(stream.detail)" : stream.detail)
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            Button("Close", systemImage: "xmark", action: close)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help(stream.isStopped ? "Close this Log Stream" : "Stop and close this Log Stream")
        }
    }
}
