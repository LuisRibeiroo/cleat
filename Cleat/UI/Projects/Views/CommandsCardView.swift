import SwiftUI

/// The Run Configurations that start a command, not an app.
struct CommandsCardView: View {
    let project: Project
    let configurations: [RunConfiguration]
    let runs: RunsViewModel

    var body: some View {
        let commands = configurations.filter { !$0.isComposable && $0.unavailableReason == nil }
        if !commands.isEmpty {
            ProjectCardView(title: "Commands") {
                FlowLayout {
                    ForEach(commands) { CommandChipView(project: project, configuration: $0, runs: runs) }
                }
            }
        }
    }
}
