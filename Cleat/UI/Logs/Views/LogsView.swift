import SwiftUI

struct LogsView: View {
    @Bindable var model: LogsViewModel

    var body: some View {
        if model.streams.isEmpty {
            ContentUnavailableView(
                "No Log Streams",
                systemImage: "text.alignleft",
                description: Text("Start a Run or attach to a Device to read its logs.")
            )
        } else {
            HSplitView {
                List(model.streams, selection: $model.selectedID) { stream in
                    LogStreamRowView(stream: stream) { Task { await model.close(stream) } }
                        .tag(stream.id)
                }
                .frame(
                    minWidth: LayoutSize.streamListMinWidth, idealWidth: LayoutSize.streamListWidth,
                    maxWidth: LayoutSize.streamListMaxWidth)
                viewer.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    @ViewBuilder
    private var viewer: some View {
        if let stream = model.selected {
            LogViewerView(stream: stream, model: model)
        } else {
            ContentUnavailableView("No Log Stream selected", systemImage: "sidebar.left")
        }
    }
}
