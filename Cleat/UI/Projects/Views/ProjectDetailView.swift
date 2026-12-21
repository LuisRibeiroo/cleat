import SwiftUI

/// The selected Project: compose a Run, run one again, or run a command.
struct ProjectDetailView: View {
    let project: Project
    let model: ProjectsViewModel
    let composer: RunComposerViewModel
    let tools: DeviceToolsViewModel
    let agentSetup: AgentSetupViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.medium) {
                ProjectHeaderView(project: project, model: model, tools: tools, agentSetup: agentSetup)
                WorktreePickerView(project: project, model: model)
                detections
                if let choices = composer.composer(for: project) {
                    RunComposerView(project: project, choices: choices, model: composer)
                }
                RecentRunsCardView(project: project, model: composer)
                CommandsCardView(project: project, configurations: configurations, runs: composer.runs)
                UnavailableCardView(configurations: configurations)
                FinishedRunsCardView(project: project, runs: composer.runs)
                if project.stacks.isEmpty && EditorConfig(project: project).presentFiles.isEmpty { nothingFound }
            }
            .padding(Spacing.large)
        }
        .nauticalSurface()
        .safeAreaInset(edge: .bottom, spacing: 0) { ActiveRunsBarView(project: project, runs: composer.runs) }
        .task(id: project.id) {
            await model.refreshWorktrees(project.id)
            await model.load(project.id)
            await composer.runs.refreshDevices()
        }
    }

    private var configurations: [RunConfiguration] { model.configurations(for: project) }

    @ViewBuilder
    private var detections: some View {
        DetectionStatusView(title: "iOS schemes", command: model.schemeDetection(for: project.id))
        DetectionStatusView(title: "Android variants", command: model.variantDetection(for: project.id))
    }

    private var nothingFound: some View {
        Text("Nothing to run yet. Cleat looked for `pubspec.yaml` with a Flutter dependency, `settings.gradle` with an Android application module, an `.xcworkspace` or `.xcodeproj`, and `.vscode/launch.json` or `tasks.json`.")
            .foregroundStyle(.secondary)
    }
}
