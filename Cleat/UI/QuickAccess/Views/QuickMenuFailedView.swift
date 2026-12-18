import SwiftUI

/// A Run that failed and was not dismissed yet: run it again, dismiss it, or read why.
struct QuickMenuFailedView: View {
    let run: Run
    let model: QuickAccessViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            HStack(spacing: Spacing.small - 2) {
                Button("Run again", systemImage: RunSymbol.run) { Task { await model.rerun(run) } }
                    .buttonStyle(.hoverProminent)
                Button("Dismiss") { model.dismiss(run) }
                    .buttonStyle(.hoverBordered)
            }
            .buttonSizing(.flexible)
            QuickMenuLogView(model: model)
        }
    }
}
