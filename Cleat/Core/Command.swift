import Observation

/// One async operation with observable running, error and result state.
@MainActor
@Observable
final class Command<Output, Failure: Error> {
    private(set) var isRunning = false
    private(set) var result: Result<Output, Failure>?
    private let action: @MainActor () async -> Result<Output, Failure>

    init(_ action: @escaping @MainActor () async -> Result<Output, Failure>) {
        self.action = action
    }

    var error: Failure? {
        if case let .failure(error) = result { return error }
        return nil
    }

    var value: Output? {
        if case let .success(value) = result { return value }
        return nil
    }

    /// Ignored while already running.
    func execute() async {
        guard !isRunning else { return }
        isRunning = true
        result = nil
        result = await action()
        isRunning = false
    }

    func reset() {
        result = nil
    }
}
