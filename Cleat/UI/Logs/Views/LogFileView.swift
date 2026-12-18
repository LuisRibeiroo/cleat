import SwiftUI

/// A Log File in the viewer, read-only.
struct LogFileView: View {
    @Bindable var model: LogsViewModel

    var body: some View {
        if let file = model.selectedFile, let stream = model.fileStream {
            VStack(spacing: 0) {
                HStack {
                    Text(file.url.path).font(.caption).monospaced().lineLimit(1).truncationMode(.middle)
                        .textSelection(.enabled)
                    Spacer()
                    Button("Reveal in Finder") { model.reveal(file.url) }.controlSize(.small)
                        .buttonStyle(.hoverAutomatic)
                }
                .padding(Spacing.small)
                Divider()
                LogViewerView(stream: stream, model: model, isReadOnly: true)
                    .id(file.url)
            }
        } else {
            ContentUnavailableView("No Log File selected", systemImage: "doc.text")
        }
    }
}
