/// Runs the tasks a Run Configuration depends on. A task named twice runs once.
@MainActor
final class TaskRunner {
    private let session: RunSession
    private let commands: CommandRequestBuilder
    private var started: [String: Task<Result<Void, RunFailure>, Never>] = [:]

    init(session: RunSession, commands: CommandRequestBuilder) {
        self.session = session
        self.commands = commands
    }

    func run(_ plan: TaskPlan) async throws(RunFailure) {
        try await task(for: plan).value.get()
    }

    private func task(for plan: TaskPlan) -> Task<Result<Void, RunFailure>, Never> {
        if let task = started[plan.label] { return task }
        let task = Task { await perform(plan) }
        started[plan.label] = task
        return task
    }

    private func perform(_ plan: TaskPlan) async -> Result<Void, RunFailure> {
        let dependencies = await runDependencies(of: plan)
        guard case .success = dependencies, let step = plan.step else { return dependencies }
        do throws(RunFailure) {
            let request = try await commands.request(for: step)
            session.stream.note("$ \(step.displayText)")
            if step.isBackground {
                try session.runInBackground(request)
            } else {
                try await session.run(request)
            }
            return .success(())
        } catch {
            return .failure(error)
        }
    }

    private func runDependencies(of plan: TaskPlan) async -> Result<Void, RunFailure> {
        if plan.runsDependenciesInSequence {
            for dependency in plan.dependencies {
                let result = await task(for: dependency).value
                guard case .success = result else { return result }
            }
            return .success(())
        }
        var outcome = Result<Void, RunFailure>.success(())
        for running in plan.dependencies.map(task) {
            if case let .failure(error) = await running.value { outcome = .failure(error) }
        }
        return outcome
    }
}
