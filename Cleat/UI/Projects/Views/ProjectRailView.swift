import SwiftUI

/// The Projects as their app icons, in the order the user drags them into.
struct ProjectRailView: View {
    @Bindable var model: ProjectsViewModel
    let runs: RunsViewModel
    let add: () -> Void

    var body: some View {
        List(selection: $model.selectedID) {
            ForEach(model.projects) { project in
                ProjectRailItemView(project: project, model: model, isRunning: isRunning(project))
                    .tag(project.id)
                    .listRowSeparator(.hidden)
                    .contextMenu {
                        Button("Remove from Cleat") { model.remove(project.id) }
                    }
            }
            .onMove { model.move(at: $0, to: $1) }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) { addButton }
        .frame(width: LayoutSize.railWidth)
        .background(Palette.paper)
    }

    private var addButton: some View {
        Button(action: add) {
            Image(systemName: "plus")
                .frame(width: LayoutSize.railIcon, height: LayoutSize.railIcon)
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.control)
                        .stroke(Palette.line, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                .contentShape(Rectangle())
        }
        .buttonStyle(.hoverPlain(in: RoundedRectangle(cornerRadius: Radius.control)))
        .padding(.bottom, Spacing.medium)
        .help("Add Project…")
        .accessibilityLabel("Add Project…")
    }

    private func isRunning(_ project: Project) -> Bool {
        runs.runs.contains { $0.project.id == project.id && $0.state.isActive }
    }
}
