import Foundation
import Observation

/// The Worktrees of each Project and the one the user picked to run from. Git is the source of
/// truth: the list is read again, never saved, so it cannot go stale on disk.
@MainActor
@Observable
final class WorktreeRepository {
    private(set) var found: [Project.ID: [Worktree]] = [:]
    /// Why a Project's worktrees could not be read.
    private(set) var problems: [Project.ID: String] = [:]
    private var picked: [Project.ID: String] = [:]
    @ObservationIgnored private let service: GitWorktreeService

    init(service: GitWorktreeService = GitWorktreeService()) {
        self.service = service
    }

    /// What the Project can run from; fewer than two means there is nothing to choose.
    func worktrees(of id: Project.ID) -> [Worktree] {
        found[id] ?? []
    }

    func refresh(_ project: Project) async {
        switch await service.worktrees(containing: project.path) {
        case let .success(all):
            let runnable = Worktree.runnable(all, forFolder: project.path)
            found[project.id] = runnable
            problems[project.id] = nil
            // A worktree that is gone cannot stay picked.
            if let path = picked[project.id], !runnable.contains(where: { $0.path == path }) { picked[project.id] = nil }
        case let .failure(error):
            found[project.id] = nil
            picked[project.id] = nil
            problems[project.id] = error.localizedDescription
        }
    }

    func pick(_ worktree: Worktree, for id: Project.ID) {
        picked[id] = worktree.path
    }

    /// The Project as the user means it now: from the worktree they picked, else the folder they
    /// added. With no other worktree it stays as it is.
    func resolve(_ project: Project) -> Project {
        let all = worktrees(of: project.id)
        guard all.count > 1 else { return project.using(nil) }
        let chosen = picked[project.id].flatMap { path in all.first { $0.path == path } }
        let own = all.first { Worktree.normalized($0.path) == Worktree.normalized(project.path) }
        return project.using(chosen ?? own)
    }

    /// The Project run from the worktree at `folder`. `nil` when it is none of its worktrees.
    func project(_ project: Project, at folder: String) -> Project? {
        let wanted = Worktree.normalized(folder)
        let match = worktrees(of: project.id).first { Worktree.normalized($0.path) == wanted }
        return match.map(project.using)
    }
}
