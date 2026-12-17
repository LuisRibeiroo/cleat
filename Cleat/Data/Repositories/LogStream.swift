import Foundation
import Observation

/// The Project and Device a Log Stream came from, and what tells it apart from the others there.
struct LogOrigin: Equatable, Sendable {
    /// `nil` for logs that no Project owns.
    var projectID: Project.ID?
    var device: Device?
    var name: String
}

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
    let origin: LogOrigin?
    let startedAt = Date.now
    /// The short name, where its Project and Device are already on screen.
    var name: String { origin?.name ?? title }
    /// Changes whenever `buffer` does. Observed instead of the buffer itself.
    private(set) var revision = 0
    private(set) var isStopped = false
    /// Where its Log File goes, relative to the configured folder.
    let fileFolder: String
    /// Set while "Write to file" is on.
    private(set) var fileURL: URL?
    @ObservationIgnored private var writer: LogFileWriter?
    @ObservationIgnored private(set) var buffer: LogBuffer
    /// Ends the Log Source.
    @ObservationIgnored var stopSource: (@MainActor () async -> Void)?

    init(title: String, detail: String, format: LogFormat, capacity: Int, fileFolder: String = "_other",
         origin: LogOrigin? = nil) {
        self.origin = origin
        self.fileFolder = fileFolder
        self.title = title
        self.detail = detail
        self.format = format
        buffer = LogBuffer(capacity: capacity)
    }

    func append(_ lines: [ParsedLine]) {
        buffer.append(lines)
        write(lines)
        revision += 1
    }

    /// Every line from now on is also appended to the file.
    func startWriting(to url: URL) throws {
        writer = try LogFileWriter(url: url)
        fileURL = url
    }

    func stopWriting() {
        writer = nil
        fileURL = nil
    }

    private func write(_ lines: [ParsedLine]) {
        do {
            try writer?.write(lines)
        } catch {
            stopWriting()
            buffer.append([ParsedLine(
                text: "Stopped writing the Log File: \(error.localizedDescription)", level: .error)])
        }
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
