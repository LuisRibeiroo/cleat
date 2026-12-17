import AppKit
import Observation

@MainActor
@Observable
final class LogsViewModel {
    var filterText = ""
    var minimumLevel: LogLevel?
    var isFollowing = true

    private let repository: LogRepository
    private let projectRepository: ProjectRepository?
    /// The owner picked on the rail while none of its Log Streams is selected.
    private var pickedOwner: Owner?
    /// The Log Stream to come back to when the rail returns to an owner.
    private var lastShown: [Owner: LogStream.ID] = [:]
    /// `repository.reveals` when Files was picked: a later request to show a stream wins.
    private var filesPickedAt: Int?

    /// Whose logs the section shows: a Project's, or those no Project owns.
    enum Owner: Hashable {
        case project(Project.ID)
        case noProject
    }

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

    /// The Log Streams of one Device.
    struct StreamGroup: Identifiable {
        var id: String
        var title: String
        var streams: [LogStream]

        @MainActor var device: Device? { streams.last?.origin?.device }
        /// The one a click on the Device shows.
        @MainActor var preferred: LogStream? { streams.last { !$0.isStopped } ?? streams.last }
    }

    private(set) var files: [LogFile] = []
    /// The open Log File, read into a stream that is not in the repository.
    private(set) var fileStream: LogStream?
    private(set) var selectedFile: LogFile?
    /// The last failed read, write or export.
    var errorMessage: String?

    init(repository: LogRepository, projects: ProjectRepository? = nil) {
        self.repository = repository
        projectRepository = projects
    }

    var tab: Tab {
        get { filesPickedAt == repository.reveals ? .files : .streams }
        set {
            filesPickedAt = newValue == .files ? repository.reveals : nil
            if newValue == .files { openFirstFileIfNeeded() }
        }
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
        // Picked before closing, so the section stays on the same owner.
        if selectedID == stream.id { selectSuccessor(of: stream) }
        await repository.close(stream.id)
    }

    private func selectSuccessor(of stream: LogStream) {
        let owner = owner(of: stream)
        let others = streams(of: owner).filter { $0.id != stream.id }
        let sameDevice = others.last { Self.deviceKey($0) == Self.deviceKey(stream) }
        pickedOwner = owner
        selectedID = (sameDevice ?? others.last)?.id
    }

    var projects: [Project] { projectRepository?.projects ?? [] }

    var owner: Owner {
        if let selected { return owner(of: selected) }
        if let pickedOwner, owners.contains(pickedOwner) { return pickedOwner }
        return owners.first ?? .noProject
    }

    /// Every Project in its own order, then the logs of none, when there are any.
    var owners: [Owner] {
        let hasOrphans = !streams(of: .noProject).isEmpty || files.contains { owner(of: $0) == .noProject }
        return projects.map { .project($0.id) } + (hasOrphans ? [.noProject] : [])
    }

    var railSelection: Owner? {
        get { owner }
        set { if let newValue { select(newValue) } }
    }

    func select(_ newOwner: Owner) {
        guard newOwner != owner else { return }
        let showsFiles = tab == .files
        if let selected { lastShown[owner] = selected.id }
        pickedOwner = newOwner
        let candidates = streams(of: newOwner)
        let remembered = candidates.first { $0.id == lastShown[newOwner] }
        selectedID = (remembered ?? candidates.last { !$0.isStopped } ?? candidates.last)?.id
        if showsFiles { tab = .files }
    }

    func isLive(_ owner: Owner) -> Bool {
        streams(of: owner).contains { !$0.isStopped }
    }

    private func streams(of owner: Owner) -> [LogStream] {
        streams.filter { self.owner(of: $0) == owner }
    }

    private func owner(of stream: LogStream) -> Owner {
        guard let id = stream.origin?.projectID, projects.contains(where: { $0.id == id }) else { return .noProject }
        return .project(id)
    }

    private func owner(of file: LogFile) -> Owner {
        guard !file.isDevice,
              let project = projects.first(where: { LogFileStore.folderName($0.name) == file.group })
        else { return .noProject }
        return .project(project.id)
    }

    /// The shown owner's Log Streams by Device, in the order each Device first appeared. A Run that
    /// needs no Device is under "No Device".
    var streamGroups: [StreamGroup] {
        let shown = streams(of: owner)
        var keys: [String] = []
        for stream in shown where !keys.contains(Self.deviceKey(stream)) { keys.append(Self.deviceKey(stream)) }
        return keys.map { key in
            let found = shown.filter { Self.deviceKey($0) == key }
            return StreamGroup(id: key, title: found[0].detail, streams: found)
        }
    }

    private static func deviceKey(_ stream: LogStream) -> String {
        stream.origin?.device?.id ?? stream.detail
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

    /// The shown owner's Log Files, newest first.
    var ownerFiles: [LogFile] {
        files.filter { owner(of: $0) == owner }
    }

    /// Those by Project and by Device; the group with the newest file first.
    var fileGroups: [FileGroup] {
        let files = ownerFiles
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

    /// Shows the newest Log File there is, whoever owns it.
    func showNewestFile() {
        reloadFiles()
        guard let file = files.first else { return }
        select(owner(of: file))
        tab = .files
        open(file)
    }

    private func openFirstFileIfNeeded() {
        let shown = ownerFiles
        if let selectedFile, shown.contains(selectedFile) { return }
        open(shown.first)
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
