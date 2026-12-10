import SwiftUI

struct LogViewerView: View {
    let stream: LogStream
    @Bindable var model: LogsViewModel

    var body: some View {
        VStack(spacing: 0) {
            controls
            Divider()
            if stream.revision > 0 && stream.buffer.droppedCount > 0 {
                Text("\(stream.buffer.droppedCount.formatted()) lines dropped")
                    .font(.caption).foregroundStyle(.secondary)
                    .padding(Spacing.tiny)
                Divider()
            }
            LogTableView(
                stream: stream, revision: stream.revision, filter: model.filter,
                isFollowing: $model.isFollowing
            )
            .overlay(alignment: .bottom) { jumpToLatest }
        }
    }

    private var controls: some View {
        HStack {
            TextField("Filter", text: $model.filterText, prompt: Text("Filter lines"))
                .textFieldStyle(.roundedBorder)
            if stream.format.providesLevels {
                Picker("Level", selection: $model.minimumLevel) {
                    Text("All levels").tag(LogLevel?.none)
                    ForEach(LogLevel.allCases.reversed(), id: \.self) { level in
                        Text(level.title).tag(LogLevel?.some(level))
                    }
                }
                .fixedSize()
            }
            Button("Clear", systemImage: "trash") { stream.clear() }
                .labelStyle(.iconOnly)
                .help("Clear the view")
        }
        .padding(Spacing.small)
    }

    @ViewBuilder
    private var jumpToLatest: some View {
        if !model.isFollowing {
            Button("Jump to latest", systemImage: "arrow.down") { model.isFollowing = true }
                .buttonStyle(.borderedProminent)
                .padding(Spacing.medium)
        }
    }
}
