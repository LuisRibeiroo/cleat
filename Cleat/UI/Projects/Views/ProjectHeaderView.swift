import SwiftUI

/// The Project's icon, name, folder and SDK, with what can be done to the Project itself.
struct ProjectHeaderView: View {
    let project: Project
    let model: ProjectsViewModel
    let tools: DeviceToolsViewModel
    let agentSetup: AgentSetupViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            HStack(spacing: Spacing.medium) {
                ProjectIconButtonView(project: project, model: model)
                title
                Spacer(minLength: Spacing.small)
                Button("Deep Link…", systemImage: "link") { tools.sheet = .deepLink(nil, project) }
                    .buttonStyle(.hoverAutomatic)
                Button("Set Up Agents…", systemImage: "sparkles") {
                    agentSetup.start(projectName: project.name, folder: project.root)
                }
                .buttonStyle(.hoverAutomatic)
                .help("Have your agent run this app and read its logs through Cleat")
                more
            }
            if let error = model.iconError ?? model.sdk(for: project.id)?.error?.localizedDescription {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).foregroundStyle(StateStyle.failed).textSelection(.enabled)
            }
        }
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: Spacing.tiny) {
            HStack(spacing: Spacing.small) {
                Text(project.name).font(.title2.weight(.bold)).lineLimit(1)
                ForEach(project.stacks, id: \.self) { StackChipView(title: $0.title) }
            }
            Text(subtitle)
                .font(.caption).monospaced().foregroundStyle(.secondary).textSelection(.enabled)
                .lineLimit(1).truncationMode(.middle).help(help)
        }
    }

    /// The folder, then the Flutter SDK it resolves to.
    private var subtitle: String {
        let sdk = model.sdk(for: project.id)
        let flutter = sdk?.value.map { "Flutter \($0.version)" } ?? (sdk?.isRunning == true ? "Asking Flutter…" : nil)
        return [(project.root as NSString).abbreviatingWithTildeInPath, flutter]
            .compactMap { $0 }.joined(separator: " · ")
    }

    private var help: String {
        let files = EditorConfig(project: project).presentFiles
        let lines = [
            project.root, model.sdk(for: project.id)?.value.map { "Flutter SDK: \($0.root)" },
            files.isEmpty ? nil : "Editor files: \(files.joined(separator: ", "))",
            detected("iOS schemes", at: project.iosSchemes?.detectedAt),
            detected("Android variants", at: project.androidVariants?.detectedAt),
        ]
        return lines.compactMap { $0 }.joined(separator: "\n")
    }

    private func detected(_ what: String, at date: Date?) -> String? {
        date.map { "\(what) detected \($0.formatted(date: .abbreviated, time: .shortened))" }
    }

    private var more: some View {
        Menu("More", systemImage: "ellipsis") {
            Button("Re-detect", systemImage: "arrow.clockwise") { Task { await model.redetect(project.id) } }
            Divider()
            Button("Remove from Cleat", systemImage: "trash", role: .destructive) { model.remove(project.id) }
        }
        .menuIndicator(.hidden)
        .labelStyle(.iconOnly)
        .fixedSize()
        .help("Re-detect, or remove from Cleat (nothing on disk changes)")
    }
}
