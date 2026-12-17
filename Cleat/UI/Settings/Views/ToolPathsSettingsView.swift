import SwiftUI

/// Every Tool Path as a tile that says whether it works.
struct ToolPathsSettingsView: View {
    let model: ToolPathsViewModel

    private let columns = Array(repeating: GridItem(.flexible(), spacing: Spacing.small), count: 2)

    var body: some View {
        PaneScrollView {
            summary
            LazyVGrid(columns: columns, spacing: Spacing.small) {
                ForEach(ToolKind.allCases) { ToolTileView(kind: $0, model: model) }
            }
            SettingsProblemView(message: model.saveError)
        }
    }

    private var summary: some View {
        HStack(spacing: Spacing.medium) {
            VStack(alignment: .leading, spacing: 2) {
                Text(headline).font(.title3.weight(.bold))
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            if model.isDetecting { ProgressView().controlSize(.small) }
            Button("Detect again") { Task { await model.detectAgain() } }
                .disabled(model.isDetecting)
        }
    }

    private var headline: String {
        if model.isChecking { return "Checking the tools…" }
        let total = ToolKind.allCases.count
        return "\(total - model.problems.count) of \(total) tools ready"
    }

    private var detail: String {
        let problems = model.problems
        if problems.isEmpty { return "Click a tool to see or change its path." }
        return "Needs attention: \(problems.map(\.title).joined(separator: ", "))."
    }
}
