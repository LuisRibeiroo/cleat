import SwiftUI

/// The past Log Files of the shown app, and the one open.
struct LogFilesView: View {
    @Bindable var model: LogsViewModel

    var body: some View {
        if model.ownerFiles.isEmpty {
            ContentUnavailableView(
                "No Log Files", systemImage: "doc.text",
                description: Text("Turn on “Write to File” on a Log Stream to keep its lines."))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            HSplitView {
                list.frame(
                    minWidth: LayoutSize.streamListMinWidth, idealWidth: LayoutSize.streamListWidth,
                    maxWidth: LayoutSize.streamListMaxWidth)
                // The list keeps its ideal width; the lines get the rest.
                LogFileView(model: model)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .layoutPriority(1)
            }
            .nauticalCard()
            .clipShape(RoundedRectangle(cornerRadius: Radius.card))
        }
    }

    private var list: some View {
        List(selection: $model.source) {
            // Under a Project the header above already names it.
            if model.owner == .noProject {
                ForEach(model.fileGroups) { group in
                    Section(group.title) { rows(group.files) }
                }
            } else {
                rows(model.ownerFiles)
            }
        }
        .scrollContentBackground(.hidden)
    }

    private func rows(_ files: [LogFile]) -> some View {
        ForEach(files) { file in
            LogFileRowView(file: file) { model.reveal(file.url) }
                .tag(LogsViewModel.Source.file(file.url))
        }
    }
}
