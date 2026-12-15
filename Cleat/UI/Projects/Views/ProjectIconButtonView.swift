import SwiftUI

/// The app icon in a Project's header. Clicking it chooses another image, and an image can be
/// dropped on it.
struct ProjectIconButtonView: View {
    let project: Project
    let model: ProjectsViewModel
    @State private var isHovering = false
    @State private var isDropTarget = false

    var body: some View {
        Button(action: choose) {
            AppIconTileView(image: model.icons[project.id], size: LayoutSize.projectHeaderIcon)
                .overlay(alignment: .bottomTrailing) { badge }
                .overlay {
                    RoundedRectangle(cornerRadius: LayoutSize.projectHeaderIcon * Radius.appIconRatio)
                        .stroke(Palette.accent, lineWidth: 2)
                        .opacity(isDropTarget ? 1 : 0)
                }
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help("Choose the app icon")
        .accessibilityLabel("Choose the app icon")
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first else { return false }
            model.setIcon(from: url, for: project.id)
            return true
        } isTargeted: { isDropTarget = $0 }
        .contextMenu {
            Button("Choose Icon…", systemImage: "photo", action: choose)
            if project.customIcon != nil {
                Button("Use Detected Icon", systemImage: "arrow.uturn.backward") {
                    Task { await model.useDetectedIcon(for: project.id) }
                }
            }
        }
    }

    private var badge: some View {
        Image(systemName: "pencil.circle.fill")
            .symbolRenderingMode(.palette)
            .foregroundStyle(.white, Palette.accent)
            .font(.title3)
            .background(Circle().fill(.background).padding(2))
            .opacity(isHovering ? 1 : 0)
            .offset(x: 4, y: 4)
            .accessibilityHidden(true)
    }

    private func choose() {
        guard let url = FilePickerService.pickImage() else { return }
        model.setIcon(from: url, for: project.id)
    }
}
