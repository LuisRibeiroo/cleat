import SwiftUI

/// One Project in the list: its app icon, name and Stacks.
struct ProjectRowView: View {
    let project: Project
    let model: ProjectsViewModel
    let isRunning: Bool

    var body: some View {
        HStack(spacing: Spacing.medium) {
            AppIconTileView(image: model.icons[project.id])
            VStack(alignment: .leading, spacing: Spacing.tiny) {
                Text(project.name).fontWeight(.semibold).lineLimit(1)
                HStack(spacing: Spacing.tiny) {
                    ForEach(project.stacks, id: \.self) { StackChipView(title: $0.title) }
                }
            }
            Spacer(minLength: Spacing.tiny)
            if isRunning {
                Image(systemName: "circle.fill").font(.caption2).foregroundStyle(StateStyle.active)
                    .accessibilityLabel("Running")
            }
        }
        .padding(.vertical, Spacing.tiny)
        .task(id: project.id) { await model.loadIcon(for: project) }
    }
}
