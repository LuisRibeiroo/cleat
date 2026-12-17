import SwiftUI

/// One command: a click runs it, or restarts it while it runs.
struct CommandChipView: View {
    let project: Project
    let configuration: RunConfiguration
    let runs: RunsViewModel

    private var isActive: Bool { runs.activeRun(configuration, of: project) != nil }

    var body: some View {
        HStack(spacing: Spacing.tiny) {
            Button(configuration.name, systemImage: isActive ? RunSymbol.restart : RunSymbol.run) {
                Task { await runs.play(configuration, of: project) }
            }
            .help(help)
            if configuration.extraArgumentsTarget != nil {
                ExtraArgumentsMenuView(project: project, configuration: configuration, runs: runs)
            }
        }
        .contextMenu {
            if isActive {
                Button("Start New Run", systemImage: RunSymbol.runAnother) {
                    Task { await runs.startAnother(configuration, of: project) }
                }
            }
        }
    }

    private var help: String {
        configuration.commandPreview(extraArguments: runs.extraArguments(for: configuration, of: project))
    }
}
