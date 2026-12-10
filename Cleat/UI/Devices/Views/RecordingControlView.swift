import SwiftUI

/// Elapsed time and Stop of a recording.
struct RecordingControlView: View {
    let recording: Recording
    let model: DeviceToolsViewModel

    var body: some View {
        if recording.isSaving {
            ProgressView().controlSize(.small)
            Text("Saving recording…").font(.caption).foregroundStyle(.secondary)
        } else {
            Image(systemName: "record.circle.fill").foregroundStyle(StateStyle.failed).accessibilityHidden(true)
            TimelineView(.periodic(from: recording.startedAt, by: 1)) { context in
                let seconds = max(context.date.timeIntervalSince(recording.startedAt), 0)
                Text(elapsed(seconds)).font(.caption).monospacedDigit()
            }
            Button("Stop Recording") { Task { await model.toggleRecording(recording.device) } }
                .controlSize(.small)
        }
    }

    private func elapsed(_ seconds: TimeInterval) -> String {
        let text = Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond))
        guard recording.remotePath != nil else { return "Recording \(text)" }
        let limit = RecordingRepository.androidLimit.formatted(.time(pattern: .minuteSecond))
        return "Recording \(text) of \(limit) max"
    }
}
