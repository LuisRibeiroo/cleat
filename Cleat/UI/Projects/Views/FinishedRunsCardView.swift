import SwiftUI

/// The Project's Runs that ended, with their logs.
struct FinishedRunsCardView: View {
    let project: Project
    let runs: RunsViewModel

    var body: some View {
        let finished = runs.runs.filter { $0.project.id == project.id && !$0.state.isActive }
        if !finished.isEmpty {
            ProjectCardView(title: "Finished Runs") {
                ForEach(finished) { RunRowView(run: $0, model: runs, showsLogButton: true) }
            }
        }
    }
}
