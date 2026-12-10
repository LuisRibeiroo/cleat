import Foundation
import Observation

/// The open Log Streams. A stopped one stays readable until closed.
@MainActor
@Observable
final class LogRepository {
    private(set) var streams: [LogStream] = []
    /// The stream the Logs section should show.
    var selectedID: LogStream.ID?

    private let settings: SettingsRepository

    init(settings: SettingsRepository) {
        self.settings = settings
    }

    var capacity: Int { settings.settings.logBufferMegabytes * 1024 * 1024 }

    var selected: LogStream? {
        streams.first { $0.id == selectedID }
    }

    func open(title: String, detail: String, format: LogFormat) -> LogStream {
        let stream = LogStream(title: title, detail: detail, format: format, capacity: capacity)
        streams.append(stream)
        selectedID = stream.id
        return stream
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

    func applyCapacity() {
        streams.forEach { $0.setCapacity(capacity) }
    }
}
