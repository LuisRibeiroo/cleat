import SwiftUI

/// The Devices with logs of the shown app, the Log Streams of one, and its lines.
struct LogStreamsView: View {
    @Bindable var model: LogsViewModel
    let runs: RunsViewModel

    private let columns = [GridItem(.adaptive(minimum: LayoutSize.deviceCardMinWidth), spacing: Spacing.small)]

    var body: some View {
        let groups = model.streamGroups
        if groups.isEmpty {
            empty
        } else {
            devices(groups)
            if let stream = model.selected,
               let group = groups.first(where: { $0.streams.contains { $0.id == stream.id } }) {
                LogStreamBarView(streams: group.streams, model: model, runs: runs)
                LogViewerView(stream: stream, model: model)
                    .nauticalCard()
                    .clipShape(RoundedRectangle(cornerRadius: Radius.card))
            } else {
                ContentUnavailableView("No Log selected", systemImage: "iphone")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func devices(_ groups: [LogsViewModel.StreamGroup]) -> some View {
        LazyVGrid(columns: columns, spacing: Spacing.small) {
            ForEach(groups) { group in
                let isSelected = group.streams.contains { $0.id == model.selectedID }
                if let stream = group.preferred {
                    LogDeviceCardView(
                        title: group.title, device: group.device, stream: stream,
                        run: runs.run(for: stream), isSelected: isSelected
                    ) {
                        if !isSelected { model.selectedID = stream.id }
                    }
                }
            }
        }
    }

    private var empty: some View {
        ContentUnavailableView {
            Label("No Logs", systemImage: "text.alignleft")
        } description: {
            Text("Start a Run, or show the app's logs from a Device. Turn on “Write to File” to keep them.")
        } actions: {
            if !model.ownerFiles.isEmpty {
                Button("Show Log Files") { model.tab = .files }.buttonStyle(.hoverAutomatic)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
