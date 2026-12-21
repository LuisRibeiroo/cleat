import SwiftUI

struct ProjectsView: View {
    @Bindable var model: ProjectsViewModel
    @Bindable var runs: RunsViewModel
    let composer: RunComposerViewModel
    let tools: DeviceToolsViewModel
    @Bindable var agentSetup: AgentSetupViewModel

    var body: some View {
        content
            .sheet(item: $runs.choice) { choice in
                RunDeviceSheet(choice: choice, model: runs)
            }
            .sheet(item: $agentSetup.request) { request in
                AgentSetupView(model: agentSetup, projectName: request.projectName)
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
                Button("Add Project…", action: addProject).buttonStyle(.hoverAutomatic)
            }
        } else {
            HStack(spacing: 0) {
                ProjectRailView(model: model, runs: runs, add: addProject)
                Divider().overlay(Palette.line)
                detail.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    @ViewBuilder
    private var detail: some View {
        if let project = model.selected {
            ProjectDetailView(project: project, model: model, composer: composer, tools: tools, agentSetup: agentSetup)
                .id(project.id)
        } else {
            ContentUnavailableView("No Project selected", systemImage: "sidebar.left")
        }
    }

    private func addProject() {
        guard let path = FilePickerService.pick(folder: true, startingAt: "") else { return }
        model.add(path: path)
    }
}
