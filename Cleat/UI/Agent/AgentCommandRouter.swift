import Foundation

/// Answers the command line's requests with what the UI already knows, through the same
/// repositories and view models, so the window and the command cannot disagree (ADR-0009).
@MainActor
final class AgentCommandRouter {
    struct Sources {
        let projects: ProjectsViewModel
        let projectRepository: ProjectRepository
        let devices: DeviceRepository
        let runs: RunRepository
        let lastRun: LastRunRepository
        let settings: SettingsRepository
        let runsModel: RunsViewModel
        let logs: LogRepository
        let deviceActions: DeviceActionsViewModel
        let navigation: WindowNavigation
    }

    /// Bumped when a request or an answer changes shape in a way old clients cannot read.
    static let protocolVersion = 1

    let sources: Sources
    /// Set once the scenes exist: bringing a window forward needs SwiftUI's environment.
    var windows = AgentWindowActions()

    init(sources: Sources) {
        self.sources = sources
    }

    /// One answer per request, except a stream, which sends a line per event and then ends.
    func handle(_ request: AgentRequest, channel: AgentChannel) async {
        let args = AgentArguments(request.args)
        if request.command == "logs.follow" {
            await follow(args, id: request.id, channel: channel)
        } else {
            channel.send(await result(for: request.command, args).response(id: request.id))
        }
    }

    private func result(for command: String, _ args: AgentArguments) async -> AgentResult {
        switch command {
        case "ping": .data(["app": "Cleat", "protocol": .number(Double(Self.protocolVersion))])
        case "doctor": await doctor(args)
        case "projects.list": projectsList()
        case "projects.add": projectsAdd(args)
        case "configs.list": await configsList(args)
        case "devices.list": await devicesList(args)
        case "runs.list": runsList(args)
        case "run": await run(args)
        case "restart": await restart(args)
        case "stop": await stop(args)
        case "reload": await reload(args)
        case "open": open(args)
        case "init.inspect": initInspect(args)
        case "init.apply": initApply(args)
        case "logs": await logs(args)
        case "logs.path": logsPath(args)
        case "logs.waitFor": await waitFor(args)
        default: .error(.usage("Unknown command “\(command)”.", next: "cleat --help"))
        }
    }

    /// The Project, run from the worktree the command names or is in. Git is asked first, because
    /// the worktrees of a Project may be anywhere on disk.
    func project(_ args: AgentArguments) async -> Result<Project, AgentError> {
        await sources.projects.refreshAllWorktrees()
        return ProjectMatcher.resolve(
            sources.projectRepository.projects, query: args.string("project"), workingFolder: args.workingFolder,
            worktree: args.string("worktree"), worktrees: sources.projects.worktrees.found)
    }
}

extension Date {
    var agentText: String { formatted(.iso8601) }
}
