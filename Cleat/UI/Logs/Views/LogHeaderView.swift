import SwiftUI

/// Whose logs these are, and the switch between Log Streams and Log Files.
struct LogHeaderView: View {
    @Bindable var model: LogsViewModel
    let projects: ProjectsViewModel

    private var project: Project? {
        model.projects.first { model.owner == .project($0.id) }
    }

    var body: some View {
        HStack(spacing: Spacing.medium) {
            title
            Spacer(minLength: Spacing.small)
            Picker("Show", selection: $model.tab) {
                Text(LogsViewModel.Tab.streams.rawValue).tag(LogsViewModel.Tab.streams)
                Text("\(LogsViewModel.Tab.files.rawValue) · \(model.ownerFiles.count)").tag(LogsViewModel.Tab.files)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
        }
        .task(id: project?.id) {
            if let project { await projects.load(project.id) }
        }
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: Spacing.tiny) {
            HStack(spacing: Spacing.small) {
                Text(project?.name ?? "Without a Project").font(.title2.weight(.bold)).lineLimit(1)
                ForEach(project?.stacks ?? [], id: \.self) { StackChipView(title: $0.title) }
            }
            Text(subtitle)
                .font(.caption).monospaced().foregroundStyle(.secondary)
                .lineLimit(1).truncationMode(.middle)
        }
    }

    private var subtitle: String {
        guard let project else { return "Device logs, other apps and removed Projects" }
        let flutter = projects.sdk(for: project.id)?.value.map { "Flutter \($0.version)" }
        return [(project.path as NSString).abbreviatingWithTildeInPath, flutter]
            .compactMap { $0 }.joined(separator: " · ")
    }
}
