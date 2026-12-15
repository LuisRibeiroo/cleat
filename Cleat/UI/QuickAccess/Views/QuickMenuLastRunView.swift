import SwiftUI

/// The last Run, ended: start it again, or read its log.
struct QuickMenuLastRunView: View {
    let model: QuickAccessViewModel

    var body: some View {
        VStack(spacing: Spacing.small) {
            Button("Run again", systemImage: "arrow.clockwise") { Task { await model.runAgain() } }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .frame(maxWidth: .infinity)
            QuickMenuLogView(model: model)
        }
    }
}
