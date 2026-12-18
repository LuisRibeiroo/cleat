import SwiftUI

/// The Log Streams of the selected Device, newest first, and the actions of the shown one's Run.
struct LogStreamBarView: View {
    let streams: [LogStream]
    @Bindable var model: LogsViewModel
    let runs: RunsViewModel

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.medium) {
            FlowLayout {
                ForEach(streams.reversed()) { stream in
                    LogStreamChipView(
                        stream: stream, isSelected: stream.id == model.selectedID,
                        // A Run that is going is ended by Stop, beside the chips.
                        canClose: stream.isStopped || runs.run(for: stream) == nil,
                        select: { model.selectedID = stream.id },
                        close: { Task { await model.close(stream) } })
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let stream = model.selected, let run = runs.run(for: stream) {
                actions(of: run)
            }
        }
    }

    private func actions(of run: Run) -> some View {
        HStack(spacing: Spacing.small) {
            if let message = run.reloadMessage {
                Text(message).font(.caption).foregroundStyle(.secondary).lineLimit(1).help(message)
            }
            RunActionsView(run: run, model: runs, highlightsReload: true)
                .buttonStyle(.hoverBordered)
                .labelStyle(.iconOnly)
        }
    }
}
