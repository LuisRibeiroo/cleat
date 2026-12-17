import AppKit
import Observation

@MainActor
@Observable
final class LogsViewModel {
    var filterText = ""
    var minimumLevel: LogLevel?
    var isFollowing = true

    private let repository: LogRepository

    enum Tab: String, CaseIterable {
        case streams = "Streams"
        case files = "Files"
    }

    struct FileGroup: Identifiable {
        var title: String
        var files: [LogFile]
        var id: String { title }
    }

    /// One entry of the list of sources, which holds Log Streams and Log Files together.
    enum Source: Hashable {
        case stream(LogStream.ID)
        case file(URL)
    }

    struct StreamGroup: Identifiable {
        var title: String
        var streams: [LogStream]
        var id: String { title }
    }

    var tab = Tab.streams
    private(set) var files: [LogFile] = []
    /// The open Log File, read into a stream that is not in the repository.
    private(set) var fileStream: LogStream?
    private(set) var selectedFile: LogFile?
    /// The last failed read, write or export.
    var errorMessage: String?

    init(repository: LogRepository) {
        self.repository = repository
    }

    var streams: [LogStream] { repository.streams }
    var selected: LogStream? { repository.selected }

    var selectedID: LogStream.ID? {
        get { repository.selectedID }
        set {
            guard newValue != repository.selectedID else { return }
            repository.selectedID = newValue
            isFollowing = true
            minimumLevel = nil
        }
    }

    var filter: LogViewport.Filter {
        LogViewport.Filter(text: filterText, minimumLevel: minimumLevel)
    }

    var display: LogDisplay { repository.display }
    var canShrinkText: Bool { display.fontSize > LogDisplay.fontSizeRange.lowerBound }
    var canEnlargeText: Bool { display.fontSize < LogDisplay.fontSizeRange.upperBound }

    var wrapsLines: Bool {
        get { display.wrapsLines }
        set {
            var changed = display
            changed.wrapsLines = newValue
            save(changed)
        }
    }

    /// Larger text with a positive `steps`, smaller with a negative one.
    func zoom(by steps: Int) {
        save(display.zoomed(by: steps))
    }

    private func save(_ display: LogDisplay) {
        switch repository.setDisplay(display) {
        case .success: errorMessage = nil
        case let .failure(error): errorMessage = error.message
        }
    }

    func close(_ stream: LogStream) async {
        await repository.close(stream.id)
    }

    /// Open Log Streams by Device, in the order each Device first appeared. A Run that needs no
    /// Device is under "No Device".
    var streamGroups: [StreamGroup] {
        var titles: [String] = []
        for stream in streams where !titles.contains(stream.detail) { titles.append(stream.detail) }
        return titles.map { title in StreamGroup(title: title, streams: streams.filter { $0.detail == title }) }
    }

    /// The selected Log Stream or Log File, whichever the viewer shows.
    var source: Source? {
        get { tab == .files ? selectedFile.map { .file($0.url) } : selectedID.map { .stream($0) } }
        set {
            switch newValue {
            case let .stream(id):
                tab = .streams
                selectedID = id
            case let .file(url):
                tab = .files
                open(files.first { $0.url == url })
            case nil: break
            }
        }
    }

    /// By Project and by Device; the group with the newest file first.
    var fileGroups: [FileGroup] {
        let titles = files.map(Self.title).reduce(into: [String]()) { found, title in
            if !found.contains(title) { found.append(title) }
        }
        return titles.map { title in FileGroup(title: title, files: files.filter { Self.title($0) == title }) }
    }

    private static func title(_ file: LogFile) -> String {
        "\(file.isDevice ? "Device" : "Project") · \(file.group)"
    }

    func reloadFiles() {
        files = LogFileStore.files(in: repository.fileRoot)
    }

    func open(_ file: LogFile?) {
        selectedFile = file
        fileStream = nil
        errorMessage = nil
        guard let file else { return }
        do {
            let lines = try LogFileStore.tail(of: file.url, limit: repository.capacity)
            let stream = LogStream(
                title: file.url.lastPathComponent, detail: file.group, format: .file,
                capacity: repository.capacity)
            stream.append(lines.compactMap(LogFormat.file.parse))
            stream.markStopped()
            fileStream = stream
            filterText = ""
            minimumLevel = nil
            isFollowing = true
        } catch {
            errorMessage = "Could not read \(file.url.lastPathComponent): \(error.localizedDescription)"
        }
    }

    func setWriting(_ isWriting: Bool, for stream: LogStream) {
        do {
            try repository.setWriting(isWriting, for: stream)
            errorMessage = nil
        } catch {
            errorMessage = "Could not write the Log File: \(error.localizedDescription)"
        }
    }

    /// Saves what the Log Buffer holds now (US-033).
    func export(_ stream: LogStream) {
        guard let url = FilePickerService.destination(named: "\(LogFileStore.folderName(stream.title)).log")
        else { return }
        write(stream, to: url)
    }

    func write(_ stream: LogStream, to url: URL) {
        do {
            try LogFileWriter.data(stream.buffer.lines.map(\.text)).write(to: url)
            errorMessage = nil
        } catch {
            errorMessage = "Could not export: \(error.localizedDescription)"
        }
    }

    func reveal(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}
