import SwiftUI

/// The Projects in their order, then the logs no Project owns.
struct LogRailView: View {
    @Bindable var model: LogsViewModel
    let projects: ProjectsViewModel

    var body: some View {
        List(selection: $model.railSelection) {
            ForEach(model.projects) { project in
                ProjectRailItemView(project: project, model: projects, isRunning: model.isLive(.project(project.id)))
                    .tag(LogsViewModel.Owner.project(project.id))
                    .listRowSeparator(.hidden)
            }
            if model.owners.contains(.noProject) {
                Divider().overlay(Palette.line).selectionDisabled().listRowSeparator(.hidden)
                LogOrphanRailItemView(isLive: model.isLive(.noProject))
                    .tag(LogsViewModel.Owner.noProject)
                    .listRowSeparator(.hidden)
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .scrollIndicators(.hidden)
        .frame(width: LayoutSize.railWidth)
        .background(Palette.paper)
    }
}
