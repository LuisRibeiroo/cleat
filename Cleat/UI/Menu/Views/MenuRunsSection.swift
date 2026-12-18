import SwiftUI

/// Active and failed Runs, and "Run again". Every action is one click from the open popover.
struct MenuRunsSection: View {
    let model: MenuViewModel
    let openWindow: () -> Void

    var body: some View {
        if !model.activeRuns.isEmpty || !model.failedRuns.isEmpty {
            MenuSectionLabelView(title: "Runs", trailing: "\(model.activeRuns.count + model.failedRuns.count)")
        }
        VStack(spacing: Spacing.small) {
            ForEach(model.activeRuns) { run in
                MenuRunCardView(run: run, model: model, openWindow: openWindow)
                    .transition(Motion.item)
            }
            ForEach(model.failedRuns) { run in
                MenuFailedRunCardView(run: run, model: model, openWindow: openWindow)
                    .transition(Motion.item)
            }
            if let last = model.lastRun {
                MenuRunAgainRowView(last: last) {
                    Task { if await !model.runAgain() { openWindow() } }
                }
            }
        }
        .motion(Motion.list, value: model.activeRuns.map(\.id))
        .motion(Motion.list, value: model.failedRuns.map(\.id))
        .padding(.top, model.activeRuns.isEmpty && model.failedRuns.isEmpty ? Spacing.medium : 0)
    }
}
