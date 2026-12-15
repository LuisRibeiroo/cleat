import SwiftUI

struct ProjectsView: View {
    @Bindable var model: ProjectsViewModel
    @Bindable var runs: RunsViewModel
    let tools: DeviceToolsViewModel

    var body: some View {
        content
            .sheet(item: $runs.choice) { choice in
                RunDeviceSheet(choice: choice, model: runs)
            }
            .toolbar {
                Button("Add Project…", systemImage: "folder.badge.plus", action: addProject)
                    .help("Add a Project folder")
            }
            .dropDestination(for: URL.self) { urls, _ in
                urls.forEach { model.add(path: $0.path(percentEncoded: false)) }
                return !urls.isEmpty
            }
    }

    @ViewBuilder
    private var content: some View {
        if model.projects.isEmpty {
            ContentUnavailableView {
                Label("No Projects", systemImage: "folder.badge.plus")
            } description: {
                Text(model.errorMessage ?? "Add a Project folder, or drop one here, to run its apps.")
            } actions: {
                Button("Add Project…", action: addProject)
            }
        } else {
            HSplitView {
                list
                    .frame(
                        minWidth: LayoutSize.streamListMinWidth, idealWidth: LayoutSize.streamListWidth,
                        maxWidth: LayoutSize.streamListMaxWidth)
                // The list keeps its ideal width; the detail gets the rest.
                detail.frame(maxWidth: .infinity, maxHeight: .infinity).layoutPriority(1)
            }
        }
    }

    private var list: some View {
        List(model.projects, selection: $model.selectedID) { project in
            ProjectRowView(project: project, model: model, isRunning: isRunning(project))
                .tag(project.id)
                .contextMenu {
                    Button("Remove from Cleat") { model.remove(project.id) }
                }
        }
        .nauticalList()
    }

    private func isRunning(_ project: Project) -> Bool {
        runs.runs.contains { $0.project.id == project.id && $0.state.isActive }
    }

    @ViewBuilder
    private var detail: some View {
        if let project = model.selected {
            ProjectDetailView(project: project, model: model, runs: runs, tools: tools)
        } else {
            ContentUnavailableView("No Project selected", systemImage: "sidebar.left")
        }
    }

    private func addProject() {
        guard let path = FilePickerService.pick(folder: true, startingAt: "") else { return }
        model.add(path: path)
    }
}
