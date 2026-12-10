import SwiftUI

struct LogsView: View {
    @Bindable var model: LogsViewModel
    @Bindable var runs: RunsViewModel

    var body: some View {
        HSplitView {
            VStack(spacing: 0) {
                Picker("Show", selection: $model.tab) {
                    ForEach(LogsViewModel.Tab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .padding(Spacing.small)
                switch model.tab {
                case .streams: LogStreamListView(model: model)
                case .files: LogFileListView(model: model)
                }
            }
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
            ContentUnavailableView("No Log Stream selected", systemImage: "sidebar.left")
        }
    }
}
