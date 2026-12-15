import SwiftUI

/// Every Log Stream and Log File in one list: open streams by Device, then past files by
/// Project or Device.
struct LogSourceListView: View {
    @Bindable var model: LogsViewModel

    var body: some View {
        List(selection: $model.source) {
            ForEach(model.streamGroups) { group in
                Section {
                    ForEach(group.streams) { stream in
                        LogStreamRowView(stream: stream) { Task { await model.close(stream) } }
                            .tag(LogsViewModel.Source.stream(stream.id))
                    }
                } header: {
                    Label(group.title, systemImage: "dot.radiowaves.left.and.right")
                }
            }
            ForEach(model.fileGroups) { group in
                Section {
                    ForEach(group.files) { file in
                        LogFileRowView(file: file) { model.reveal(file.url) }
                            .tag(LogsViewModel.Source.file(file.url))
                    }
                } header: {
                    Label(group.title, systemImage: "doc.text")
                }
            }
        }
        .nauticalList()
        .overlay {
            if model.streams.isEmpty && model.files.isEmpty {
                ContentUnavailableView(
                    "No Logs", systemImage: "text.alignleft",
                    description: Text("Start a Run or show a Device's logs. Turn on “Write to File” to keep them."))
            }
        }
        .onAppear { model.reloadFiles() }
    }
}
