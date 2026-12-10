import SwiftUI

/// Past Log Files, grouped by Project and Device.
struct LogFileListView: View {
    @Bindable var model: LogsViewModel

    var body: some View {
        List(selection: Binding(
            get: { model.selectedFile?.url },
            set: { url in model.open(model.files.first { $0.url == url }) }
        )) {
            ForEach(model.fileGroups) { group in
                Section(group.title) {
                    ForEach(group.files) { file in
                        row(file).tag(file.url)
                    }
                }
            }
        }
        .overlay {
            if model.files.isEmpty {
                ContentUnavailableView(
                    "No Log Files", systemImage: "doc.text",
                    description: Text("Turn on “Write to File” on a Log Stream."))
            }
        }
        .onAppear { model.reloadFiles() }
    }

    private func row(_ file: LogFile) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(file.modifiedAt, format: .dateTime.day().month().hour().minute())
            Text(Int64(file.size), format: .byteCount(style: .file))
                .font(.caption).foregroundStyle(.secondary)
        }
        .contextMenu {
            Button("Reveal in Finder") { model.reveal(file.url) }
        }
    }
}
