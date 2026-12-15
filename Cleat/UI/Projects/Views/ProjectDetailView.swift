import SwiftUI

struct ProjectDetailView: View {
    let project: Project
    let model: ProjectsViewModel
    let runs: RunsViewModel
    let tools: DeviceToolsViewModel

    var body: some View {
        List {
            Section {
                header
            }
            if project.stacks.contains(.flutter) {
                Section("Flutter SDK") { sdk }
            }
            detections
            RunConfigurationSections(project: project, model: model, runs: runs)
            if project.stacks.isEmpty && editorFiles.isEmpty {
                Section { nothingFound }
            }
        }
        .nauticalList()
        .task(id: project.id) { await model.load(project.id) }
    }

    private var editorFiles: [String] { EditorConfig(root: project.path).presentFiles }

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            HStack(alignment: .top, spacing: Spacing.medium) {
                ProjectIconButtonView(project: project, model: model)
                VStack(alignment: .leading, spacing: Spacing.tiny) {
                    Text(project.name).font(.title2.weight(.bold)).lineLimit(1)
                    HStack(spacing: Spacing.tiny) {
                        ForEach(project.stacks, id: \.self) { StackChipView(title: $0.title) }
                    }
                    Text(project.path).font(.caption).monospaced().foregroundStyle(.secondary).textSelection(.enabled)
                        .lineLimit(1).truncationMode(.middle).help(project.path)
                    if !editorFiles.isEmpty {
                        Text("Editor files: \(editorFiles.joined(separator: ", "))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            if let error = model.iconError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).foregroundStyle(StateStyle.failed).textSelection(.enabled)
            }
            HStack {
                Button("Deep Link…") { tools.sheet = .deepLink(nil, project) }
                Button("Re-detect") { Task { await model.redetect(project.id) } }
                Spacer()
                Button("Remove", role: .destructive) { model.remove(project.id) }
                    .help("Remove from Cleat. Nothing on disk changes.")
            }
            .controlSize(.small)
        }
    }

    @ViewBuilder
    private var sdk: some View {
        let command = model.sdk(for: project.id)
        if let sdk = command?.value {
            Text("\(sdk.version) · \(sdk.root)").font(.callout).textSelection(.enabled)
        } else if let error = command?.error {
            Label(error.localizedDescription, systemImage: "exclamationmark.triangle")
                .foregroundStyle(.secondary).textSelection(.enabled)
        } else {
            HStack {
                ProgressView().controlSize(.small)
                Text("Asking Flutter…").foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var detections: some View {
        DetectionStatusView(
            title: "iOS schemes", command: model.schemeDetection(for: project.id),
            detectedAt: project.iosSchemes?.detectedAt)
        DetectionStatusView(
            title: "Android variants", command: model.variantDetection(for: project.id),
            detectedAt: project.androidVariants?.detectedAt)
    }

    private var nothingFound: some View {
        Text("Nothing to run yet. Cleat looked for `pubspec.yaml` with a Flutter dependency, `settings.gradle` with an Android application module, an `.xcworkspace` or `.xcodeproj`, and `.vscode/launch.json` or `tasks.json`.")
            .foregroundStyle(.secondary)
    }
}
