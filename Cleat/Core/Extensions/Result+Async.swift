extension Result {
    /// `flatMap` for a transformation that has to await.
    @MainActor
    func asyncFlatMap<NewSuccess>(
        _ transform: @MainActor (Success) async -> Result<NewSuccess, Failure>
    ) async -> Result<NewSuccess, Failure> {
        switch self {
        case let .success(value): await transform(value)
        case let .failure(error): .failure(error)
        }
    }
}
