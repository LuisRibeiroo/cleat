import Foundation
import Observation

/// The sequence of lines from one Log Source (see CONTEXT.md).
@MainActor
@Observable
final class LogStream: Identifiable {
    /// Rewrites the lines of a source before they are kept, e.g. a machine protocol.
    typealias Transform = @MainActor ([ParsedLine]) -> [ParsedLine]

    nonisolated let id = UUID()
    let title: String
    let detail: String
    let format: LogFormat
    /// Changes whenever `buffer` does. Observed instead of the buffer itself.
    private(set) var revision = 0
    private(set) var isStopped = false
    @ObservationIgnored private(set) var buffer: LogBuffer
    /// Ends the Log Source.
    @ObservationIgnored var stopSource: (@MainActor () async -> Void)?

    init(title: String, detail: String, format: LogFormat, capacity: Int) {
        self.title = title
        self.detail = detail
        self.format = format
        buffer = LogBuffer(capacity: capacity)
    }

    func append(_ lines: [ParsedLine]) {
        buffer.append(lines)
        revision += 1
    }

    /// A line from Cleat itself, e.g. the command being run.
    func note(_ text: String, level: LogLevel? = nil) {
        append([ParsedLine(text: text, level: level)])
    }

    /// Appends everything `chunks` produces, in batches.
    func ingest(_ chunks: AsyncStream<OutputChunk>, transform: Transform? = nil) async {
        await LineBatcher(format: format).consume(chunks) { [weak self] lines in
            self?.append(transform?(lines) ?? lines)
        }
    }

    func setCapacity(_ capacity: Int) {
        buffer.capacity = capacity
        revision += 1
    }

    func clear() {
        buffer.clear()
        revision += 1
    }

    func markStopped() {
        isStopped = true
    }

    func stop() async {
        await stopSource?()
        markStopped()
    }
}
