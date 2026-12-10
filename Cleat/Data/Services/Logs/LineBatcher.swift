import Foundation

/// Reads a process's output off the main thread and hands over lines in batches, so the
/// UI updates a few times a second and not once per line.
actor LineBatcher {
    static let interval: Duration = .milliseconds(100)

    private let format: LogFormat
    private var output = LineSplitter()
    private var errors = LineSplitter()
    private var pending: [ParsedLine] = []
    private var isFinished = false

    init(format: LogFormat) {
        self.format = format
    }

    /// Returns once `chunks` ends and every line was delivered.
    nonisolated func consume(
        _ chunks: AsyncStream<OutputChunk>, deliver: @escaping @MainActor ([ParsedLine]) -> Void
    ) async {
        let reader = Task.detached {
            for await chunk in chunks {
                await self.add(chunk)
            }
            await self.finish()
        }
        while await !isDone {
            try? await Task.sleep(for: Self.interval)
            let batch = await take()
            if !batch.isEmpty { await deliver(batch) }
        }
        await reader.value
    }

    private var isDone: Bool { isFinished && pending.isEmpty }

    private func add(_ chunk: OutputChunk) {
        let lines = switch chunk.channel {
        case .standardOutput: output.add(chunk.data)
        case .standardError: errors.add(chunk.data)
        }
        pending.append(contentsOf: lines.compactMap(format.parse))
    }

    private func finish() {
        pending.append(contentsOf: (output.finish() + errors.finish()).compactMap(format.parse))
        isFinished = true
    }

    private func take() -> [ParsedLine] {
        defer { pending = [] }
        return pending
    }
}
