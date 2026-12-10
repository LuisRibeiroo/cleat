import SwiftUI

/// The Run Configurations of a Project, grouped by where they come from.
struct RunConfigurationSections: View {
    let project: Project
    let model: ProjectsViewModel

    var body: some View {
        let all = model.configurations(for: project.id)
        section("From the project", all.filter { if case .stack = $0.source { true } else { false } })
        section("launch.json", all.filter { $0.source == .launch })
        section("tasks.json", all.filter { $0.source == .tasks })
    }

    @ViewBuilder
    private func section(_ title: String, _ configurations: [RunConfiguration]) -> some View {
        if !configurations.isEmpty {
            Section(title) {
                ForEach(configurations) { configuration in
                    RunConfigurationRowView(configuration: configuration)
                }
            }
        }
    }
}
