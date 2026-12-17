import SwiftUI

/// One Project on the rail: its app icon, and a dot while something of it runs.
struct ProjectRailItemView: View {
    let project: Project
    let model: ProjectsViewModel
    let isRunning: Bool

    var body: some View {
        icon
            .overlay(alignment: .topTrailing) {
                if isRunning {
                    Circle().fill(StateStyle.active)
                        .frame(width: LayoutSize.statusDot, height: LayoutSize.statusDot)
                }
            }
            .padding(.vertical, Spacing.tiny)
            .frame(maxWidth: .infinity)
            .help(project.name)
            .accessibilityElement()
            .accessibilityLabel(isRunning ? "\(project.name), running" : project.name)
            .task(id: project.id) { await model.loadIcon(for: project) }
    }

    /// Without an app icon, the initial tells the Projects apart.
    @ViewBuilder
    private var icon: some View {
        if let image = model.icons[project.id] {
            AppIconTileView(image: image, size: LayoutSize.railIcon)
        } else {
            Text(project.name.prefix(1).uppercased())
                .font(.title3.weight(.bold))
                .foregroundStyle(.secondary)
                .frame(width: LayoutSize.railIcon, height: LayoutSize.railIcon)
                .background(Palette.field, in: RoundedRectangle(cornerRadius: LayoutSize.railIcon * Radius.appIconRatio))
        }
    }
}
