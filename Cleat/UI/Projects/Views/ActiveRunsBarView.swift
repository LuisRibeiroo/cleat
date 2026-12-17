import SwiftUI

/// The Project's Runs that are going, kept in sight under the page.
struct ActiveRunsBarView: View {
    let project: Project
    let runs: RunsViewModel

    var body: some View {
        let active = runs.runs.filter { $0.project.id == project.id && $0.state.isActive }
        if !active.isEmpty {
            ViewThatFits(in: .vertical) {
                list(active)
                ScrollView { list(active) }
            }
            .frame(maxHeight: LayoutSize.runsBarMaxHeight)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Spacing.large)
            .padding(.vertical, Spacing.small)
            .background(Palette.sand)
        }
    }

    private func list(_ active: [Run]) -> some View {
        VStack(spacing: Spacing.small) {
            ForEach(active) { run in
                RunRowView(run: run, model: runs, showsLogButton: true)
                    .padding(Spacing.small + 2)
                    .background(StateStyle.active.opacity(Tint.row), in: RoundedRectangle(cornerRadius: Radius.card))
                    .overlay(
                        RoundedRectangle(cornerRadius: Radius.card)
                            .strokeBorder(StateStyle.active.opacity(Tint.border)))
            }
        }
    }
}
