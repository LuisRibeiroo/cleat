import SwiftUI

/// Progress, failure or age of a cached detection.
struct DetectionStatusView: View {
    let title: String
    let command: Command<Void, ToolError>?
    let detectedAt: Date?

    var body: some View {
        if command?.isRunning == true {
            HStack {
                ProgressView().controlSize(.small)
                Text("Detecting \(title)…").foregroundStyle(.secondary)
            }
        } else if let error = command?.error {
            Label("\(title): \(error.localizedDescription)", systemImage: "exclamationmark.triangle")
                .font(.caption).monospaced().foregroundStyle(.secondary).textSelection(.enabled)
        } else if let detectedAt {
            Text("\(title) detected \(detectedAt.formatted(date: .abbreviated, time: .shortened))")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}
