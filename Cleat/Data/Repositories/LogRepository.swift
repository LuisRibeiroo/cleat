import Foundation
import Observation

/// The open Log Streams. A stopped one stays readable until closed.
@MainActor
@Observable
final class LogRepository {
    private(set) var streams: [LogStream] = []
    /// The stream the Logs section should show.
    var selectedID: LogStream.ID?
    /// Counts the requests to show a stream, so the Logs section can tell one from a selection
    /// of its own.
    private(set) var reveals = 0

    private let settings: SettingsRepository

    init(settings: SettingsRepository) {
        self.settings = settings
    }

    var capacity: Int { settings.settings.logBufferMegabytes * 1024 * 1024 }

    var selected: LogStream? {
        streams.first { $0.id == selectedID }
    }

    func open(
        title: String, detail: String, format: LogFormat, fileFolder: String = "_other", origin: LogOrigin? = nil
    ) -> LogStream {
        let stream = LogStream(
            title: title, detail: detail, format: format, capacity: capacity, fileFolder: fileFolder,
            origin: origin)
        streams.append(stream)
        reveal(stream.id)
        return stream
    }

    /// Asks the Logs section to show a Log Stream.
    func reveal(_ id: LogStream.ID) {
        selectedID = id
        reveals += 1
    }

    func stream(_ id: LogStream.ID) -> LogStream? {
        streams.first { $0.id == id }
    }

    /// Stops the Log Source and removes the stream.
    func close(_ id: LogStream.ID) async {
        guard let stream = stream(id) else { return }
        await stream.stop()
        streams.removeAll { $0.id == id }
        if selectedID == id { selectedID = streams.last?.id }
    }

    var fileRoot: String { settings.settings.logFolder }

    var display: LogDisplay { settings.settings.logDisplay }

    func setDisplay(_ display: LogDisplay) -> Result<Void, StoreError> {
        var updated = settings.settings
        updated.logDisplay = display
        return settings.save(updated)
    }

    func setWriting(_ isWriting: Bool, for stream: LogStream) throws {
        guard isWriting else { return stream.stopWriting() }
        try stream.startWriting(to: LogFileStore.url(root: fileRoot, folder: stream.fileFolder, id: stream.id))
    }

    /// Deletes Log Files past the retention (US-034).
    func deleteExpiredFiles() {
        LogFileStore.deleteExpired(
            in: fileRoot, days: settings.settings.logRetentionDays,
            keeping: Set(streams.compactMap(\.fileURL)))
    }

    func applyCapacity() {
        streams.forEach { $0.setCapacity(capacity) }
    }
}
