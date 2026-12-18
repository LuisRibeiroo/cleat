import SwiftUI

/// A screen recording under way: its Device, for how long, and Stop. The whole row stops it.
struct MenuRecordingRowView: View {
    let recording: Recording
    let model: MenuViewModel

    var body: some View {
        HStack(spacing: Spacing.small) {
            Circle().fill(StateStyle.failed)
                .frame(width: LayoutSize.menuBandDot, height: LayoutSize.menuBandDot)
                .accessibilityHidden(true)
            Text("Recording").fontWeight(.bold).foregroundStyle(StatusTone.failed.text)
            elapsed
            Spacer()
            Button("Stop", systemImage: "stop.fill", action: stop)
                .buttonStyle(.hoverBordered)
                .controlSize(.small)
                .disabled(recording.isSaving)
                .help("Stop Recording")
        }
        .padding(.horizontal, Spacing.medium)
        .padding(.vertical, Spacing.small)
        .hoverHighlight(radius: Radius.card)
        .background(StateStyle.failed.opacity(Tint.band), in: shape)
        .overlay(shape.stroke(StateStyle.failed.opacity(Tint.border)))
        .onRowTap(perform: stop)
        .padding(.horizontal, Spacing.medium)
    }

    private func stop() {
        guard !recording.isSaving else { return }
        Task { await model.stopRecording(recording) }
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Radius.card) }

    private var elapsed: some View {
        TimelineView(.periodic(from: recording.startedAt, by: 1)) { context in
            Text("\(recording.device.name) · \(recording.startedAt.elapsedText(now: context.date))")
                .font(.caption.monospacedDigit()).foregroundStyle(.secondary).lineLimit(1)
        }
    }
}
