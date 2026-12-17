import SwiftUI

/// Progress or failure of a detection. Its age is in the header's tooltip.
struct DetectionStatusView: View {
    let title: String
    let command: Command<Void, ToolError>?

    var body: some View {
        if command?.isRunning == true {
            HStack {
                ProgressView().controlSize(.small)
                Text("Detecting \(title)…").foregroundStyle(.secondary)
            }
        } else if let error = command?.error {
            Label("\(title): \(error.localizedDescription)", systemImage: "exclamationmark.triangle")
                .font(.caption).monospaced().foregroundStyle(.secondary).textSelection(.enabled)
        }
    }
}
