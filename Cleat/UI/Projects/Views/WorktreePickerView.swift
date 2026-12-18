import SwiftUI

/// Which worktree of the Project to run from. Shown only when the repository has more than one.
struct WorktreePickerView: View {
    let project: Project
    let model: ProjectsViewModel

    var body: some View {
        let all = model.worktrees.worktrees(of: project.id)
        if let problem = model.worktrees.problems[project.id] {
            Label("Could not list the worktrees: \(problem)", systemImage: "exclamationmark.triangle.fill")
                .font(.caption).foregroundStyle(StateStyle.failed).textSelection(.enabled)
        } else if all.count > 1 {
            ProjectCardView {
                VStack(alignment: .leading, spacing: Spacing.small) {
                    header
                    FlowLayout {
                        ForEach(all) { worktree in
                            ComposerChipView(title: worktree.name, isSelected: worktree.path == project.root) {
                                Task { await model.pick(worktree, for: project.id) }
                            }
                            .help(help(of: worktree))
                        }
                    }
                    Text((project.root as NSString).abbreviatingWithTildeInPath)
                        .font(.caption).monospaced().foregroundStyle(.secondary).textSelection(.enabled)
                        .lineLimit(1).truncationMode(.middle)
                    missing
                }
            }
        }
    }

    private var header: some View {
        HStack {
            Text("Worktree").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            Spacer()
            Button("Refresh", systemImage: "arrow.clockwise") { Task { await model.refreshWorktrees(project.id) } }
                .labelStyle(.iconOnly).buttonStyle(.hoverBorderless)
                .help("Ask git again which worktrees there are")
        }
    }

    @ViewBuilder
    private var missing: some View {
        let files = model.missingFiles(of: project)
        if !files.isEmpty {
            Label("Not here, but in the Project folder: \(files.joined(separator: ", "))", systemImage: "exclamationmark.triangle.fill")
                .font(.caption).foregroundStyle(StateStyle.pending)
                .help("Git does not copy files it ignores into a worktree. A build that needs them can fail.")
        }
    }

    private func help(of worktree: Worktree) -> String {
        [worktree.path, worktree.isLocked ? "Locked" : nil].compactMap { $0 }.joined(separator: " · ")
    }
}
