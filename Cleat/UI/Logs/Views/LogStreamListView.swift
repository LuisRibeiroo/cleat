import SwiftUI

struct LogStreamListView: View {
    @Bindable var model: LogsViewModel

    var body: some View {
        List(model.streams, selection: $model.selectedID) { stream in
            LogStreamRowView(stream: stream) { Task { await model.close(stream) } }
                .tag(stream.id)
        }
        .overlay {
            if model.streams.isEmpty {
                ContentUnavailableView(
                    "No Log Streams", systemImage: "text.alignleft",
                    description: Text("Start a Run or show a Device's logs."))
            }
        }
    }
}
