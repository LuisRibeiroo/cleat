import SwiftUI

struct LogsView: View {
    @Bindable var model: LogsViewModel
    @Bindable var runs: RunsViewModel

    var body: some View {
        HSplitView {
            LogSourceListView(model: model)
                .frame(
                    minWidth: LayoutSize.streamListMinWidth, idealWidth: LayoutSize.streamListWidth,
                    maxWidth: LayoutSize.streamListMaxWidth)
            VStack(spacing: 0) {
                if let message = model.errorMessage {
                    Label(message, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(StateStyle.failed)
                        .padding(Spacing.small)
                }
                viewer.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            // The list keeps its ideal width; the lines get the rest.
            .layoutPriority(1)
        }
        .nauticalSurface()
        // A Run's "Show Log" picks a stream from outside the list.
        .onChange(of: model.selectedID) { _, id in
            if id != nil { model.tab = .streams }
        }
    }

    @ViewBuilder
    private var viewer: some View {
        if model.tab == .files {
            LogFileView(model: model)
        } else if let stream = model.selected {
            VStack(spacing: 0) {
                if let run = runs.run(for: stream) {
                    RunRowView(run: run, model: runs).padding(Spacing.small)
                    Divider()
                }
                LogViewerView(stream: stream, model: model)
            }
            .sheet(item: $runs.choice) { choice in
                RunDeviceSheet(choice: choice, model: runs)
            }
        } else {
            ContentUnavailableView("No Log selected", systemImage: "sidebar.left")
        }
    }
}
