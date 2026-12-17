import SwiftUI

/// Logs by app: the Projects on a rail, then the Device, then the Log Stream.
struct LogsView: View {
    @Bindable var model: LogsViewModel
    @Bindable var runs: RunsViewModel
    let projects: ProjectsViewModel

    var body: some View {
        content
            .nauticalSurface()
            .onAppear { model.reloadFiles() }
            .sheet(item: $runs.choice) { choice in
                RunDeviceSheet(choice: choice, model: runs)
            }
    }

    @ViewBuilder
    private var content: some View {
        if model.owners.isEmpty {
            ContentUnavailableView(
                "No Logs", systemImage: "text.alignleft",
                description: Text("Add a Project and start a Run, or show a Device's logs."))
        } else {
            HStack(spacing: 0) {
                LogRailView(model: model, projects: projects)
                Divider().overlay(Palette.line)
                detail.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            LogHeaderView(model: model, projects: projects)
            if let message = model.errorMessage {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(StateStyle.failed)
            }
            if model.tab == .files {
                LogFilesView(model: model)
            } else {
                LogStreamsView(model: model, runs: runs)
            }
        }
        .padding(Spacing.medium)
    }
}
