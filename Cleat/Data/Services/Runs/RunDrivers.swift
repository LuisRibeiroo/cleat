import Foundation

/// Starts one kind of Run Configuration and returns when it ends.
@MainActor
protocol RunDriver {
    func drive(_ run: Run) async throws(RunFailure)
}

/// Picks the driver for a Run Configuration.
@MainActor
struct RunDrivers {
    let tools: any ToolInvoking
    let commands: CommandRequestBuilder
    /// Where Cleat keeps Xcode's derived data.
    let buildDirectory: URL

    func driver(for kind: RunConfiguration.Kind) -> any RunDriver {
        switch kind {
        case let .flutter(launch): FlutterDriver(launch: launch, tools: tools)
        case let .android(module, variant): AndroidDriver(module: module, variant: variant, tools: tools)
        case let .ios(root, container, scheme, configuration):
            IOSDriver(
                target: .init(root: root, container: container, scheme: scheme, configuration: configuration),
                tools: tools, buildDirectory: buildDirectory)
        case let .command(step): CommandDriver(step: step, commands: commands)
        case .tasksOnly: CommandDriver(step: nil, commands: commands)
        }
    }
}

struct CommandDriver: RunDriver {
    let step: CommandStep?
    let commands: CommandRequestBuilder

    func drive(_ run: Run) async throws(RunFailure) {
        // A task that only groups others is done once they are.
        guard let base = step else { return run.markRunning() }
        let step = base.appending(run.extraArguments, words: try run.extraWords())
        let request = try await commands.request(for: step)
        run.stream.note("$ \(step.displayText)")
        let process = try run.session.spawn(request)
        run.markRunning()
        let code = await run.session.follow(process)
        guard code == 0 else { throw RunSession.exited(request, code: code) }
    }
}

extension ToolInvoking {
    /// For a Run, where a missing tool ends it.
    func runRequest(_ tool: Tool, _ arguments: [String], in directory: String?)
        async throws(RunFailure) -> ProcessRequest {
        switch await request(tool, arguments, in: directory) {
        case let .success(request): return request
        case let .failure(error): throw RunFailure(message: error.localizedDescription)
        }
    }

    /// A short step whose output is read rather than streamed.
    func runOutput(_ tool: Tool, _ arguments: [String]) async throws(RunFailure) -> String {
        switch await run(tool, arguments) {
        case let .success(output): return output.text
        case let .failure(error): throw RunFailure(message: error.localizedDescription)
        }
    }
}
