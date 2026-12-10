import SwiftUI

/// "Write to file", Export and Clear of a live Log Stream.
struct LogStreamActionsView: View {
    let stream: LogStream
    let model: LogsViewModel

    var body: some View {
        Toggle("Write to File", systemImage: "square.and.arrow.down", isOn: Binding(
            get: { stream.fileURL != nil },
            set: { model.setWriting($0, for: stream) }
        ))
        .toggleStyle(.button)
        .labelStyle(.iconOnly)
        .help("Append every new line to a Log File")
        Button("Export…", systemImage: "square.and.arrow.up") { model.export(stream) }
            .labelStyle(.iconOnly)
            .help("Export the lines in memory")
        Button("Clear", systemImage: "trash") { stream.clear() }
            .labelStyle(.iconOnly)
            .help("Clear the view")
    }
}
