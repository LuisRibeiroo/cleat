import Foundation
import Testing
@testable import Cleat

private func lines(_ texts: [String], level: LogLevel? = nil) -> [ParsedLine] {
    texts.map { ParsedLine(text: $0, level: level) }
}

/// Room for exactly `count` one-character lines.
private func capacity(_ count: Int) -> Int {
    count * (LogBuffer.lineOverhead + 1)
}

struct LogBufferTests {
    @Test func dropsOldestLinesOverTheCap() {
        var buffer = LogBuffer(capacity: capacity(3))
        buffer.append(lines(["a", "b", "c", "d", "e"]))
        #expect(buffer.lines.map(\.text) == ["c", "d", "e"])
        #expect(buffer.lines.map(\.id) == [2, 3, 4])
        #expect(buffer.droppedCount == 2)
        #expect(buffer.byteCount == capacity(3))
    }

    @Test func staysCappedOverManyBatches() {
        var buffer = LogBuffer(capacity: capacity(10))
        for index in 0..<1000 { buffer.append(lines(["\(index % 10)"])) }
        #expect(buffer.lines.count == 10)
        #expect(buffer.droppedCount == 990)
        #expect(buffer.lines.last?.id == 999)
    }

    @Test func aLineBiggerThanTheCapIsNotKept() {
        var buffer = LogBuffer(capacity: 10)
        buffer.append(lines(["a very long line"]))
        #expect(buffer.lines.isEmpty)
        #expect(buffer.droppedCount == 1)
        #expect(buffer.byteCount == 0)
    }

    @Test func countsMultibyteText() {
        var buffer = LogBuffer(capacity: 1000)
        buffer.append(lines(["é"]))
        #expect(buffer.byteCount == LogBuffer.lineOverhead + 2)
    }

    @Test func shrinkingTheCapDropsAtOnce() {
        var buffer = LogBuffer(capacity: capacity(4))
        buffer.append(lines(["a", "b", "c", "d"]))
        buffer.capacity = capacity(1)
        #expect(buffer.lines.map(\.text) == ["d"])
    }

    @Test func clearKeepsCountingIdentifiers() {
        var buffer = LogBuffer(capacity: capacity(2))
        buffer.append(lines(["a", "b", "c"]))
        buffer.clear()
        buffer.append(lines(["d"]))
        #expect(buffer.droppedCount == 0)
        #expect(buffer.lines.map(\.id) == [3])
    }
}

struct LogViewportTests {
    private func texts(_ viewport: LogViewport) -> [String] {
        (0..<viewport.count).map { viewport[$0].text }
    }

    @Test func filtersByTextIgnoringCaseAndKeepsUpWithTheBuffer() {
        var buffer = LogBuffer(capacity: 10_000)
        var viewport = LogViewport()
        let filter = LogViewport.Filter(text: "ERR")
        buffer.append(lines(["err 1", "ok", "Err 2"]))
        viewport.update(from: buffer, filter: filter)
        #expect(texts(viewport) == ["err 1", "Err 2"])
        buffer.append(lines(["error 3", "fine"]))
        viewport.update(from: buffer, filter: filter)
        #expect(texts(viewport) == ["err 1", "Err 2", "error 3"])
    }

    @Test func forgetsDroppedLines() {
        var buffer = LogBuffer(capacity: capacity(2))
        var viewport = LogViewport()
        buffer.append(lines(["x", "x"]))
        viewport.update(from: buffer, filter: .init(text: "x"))
        buffer.append(lines(["y", "x"]))
        viewport.update(from: buffer, filter: .init(text: "x"))
        #expect(viewport.count == 1)
        #expect(viewport[0].id == 3)
    }

    @Test func saysWhichRowsLeftAndArrived() {
        var buffer = LogBuffer(capacity: capacity(3))
        var viewport = LogViewport()
        buffer.append(lines(["x", "x"]))
        #expect(viewport.update(from: buffer, filter: .init()) == .init(removed: 0, appended: 2))
        buffer.append(lines(["x", "x"]))
        #expect(viewport.update(from: buffer, filter: .init()) == .init(removed: 1, appended: 2))
        #expect(viewport.update(from: buffer, filter: .init()) == .init(removed: 0, appended: 0))
        // Another filter changes every row.
        #expect(viewport.update(from: buffer, filter: .init(text: "x")) == nil)
        buffer.append(lines(["y", "y", "x"]))
        #expect(viewport.update(from: buffer, filter: .init(text: "x")) == .init(removed: 3, appended: 1))
        buffer.clear()
        #expect(viewport.update(from: buffer, filter: .init(text: "x")) == .init(removed: 1, appended: 0))
        buffer.append(lines(["x"]))
        #expect(viewport.update(from: buffer, filter: .init(text: "x")) == .init(removed: 0, appended: 1))
    }

    @Test @MainActor func wrappingAndTextSizeAreKept() {
        let folder = TemporaryFolder()
        let model = LogsViewModel(repository: LogRepository(settings: SettingsRepository(directory: folder.url)))
        #expect(model.wrapsLines && model.display.fontSize == 11)
        model.wrapsLines = false
        model.zoom(by: 100)
        #expect(!model.canEnlargeText && model.canShrinkText)
        #expect(SettingsRepository(directory: folder.url).settings.logDisplay
            == LogDisplay(wrapsLines: false, fontSize: LogDisplay.fontSizeRange.upperBound))
    }

    @Test func filtersByMinimumLevel() {
        var buffer = LogBuffer(capacity: 10_000)
        buffer.append(lines(["d"], level: .debug) + lines(["w"], level: .warning) + lines(["e"], level: .error))
        var viewport = LogViewport()
        viewport.update(from: buffer, filter: .init(minimumLevel: .warning))
        #expect(texts(viewport) == ["w", "e"])
        viewport.update(from: buffer, filter: .init())
        #expect(viewport.count == 3)
        #expect(viewport.row(of: 2) == 2)
        #expect(viewport.row(of: 9) == nil)
    }
}

struct LogInputTests {
    @Test func splitsLinesAcrossChunks() {
        var splitter = LineSplitter()
        #expect(splitter.add(Data("hel".utf8)) == [])
        #expect(splitter.add(Data("lo\r\nwor".utf8)) == ["hello"])
        #expect(splitter.finish() == ["wor"])
        #expect(splitter.finish() == [])
    }

    @Test func stripsColorCodesAndSurvivesInvalidUTF8() {
        var splitter = LineSplitter()
        #expect(splitter.add(Data("\u{1B}[31mred\u{1B}[0m\n".utf8)) == ["red"])
        #expect(splitter.add(Data([0xFF, 0x0A])) == ["\u{FFFD}"])
    }

    @Test(arguments: [
        ("12-10 00:00:00.000  100  101 E flutter : boom", LogLevel.error),
        ("12-10 00:00:00.000  100  101 W Tag: careful", .warning),
        ("12-10 00:00:00.000  100  101 D Tag: detail", .debug),
    ])
    func readsLogcatLevels(line: String, level: LogLevel) {
        #expect(LogFormat.logcat.parse(line)?.level == level)
        #expect(LogFormat.logcat.parse("--------- beginning of main")?.level == nil)
    }

    @Test @MainActor func ingestDeliversEveryLine() async {
        let stream = LogStream(title: "t", detail: "d", format: .plain, capacity: 1_000_000)
        let (chunks, continuation) = AsyncStream.makeStream(of: OutputChunk.self)
        continuation.yield(OutputChunk(channel: .standardOutput, data: Data("a\nb".utf8)))
        continuation.yield(OutputChunk(channel: .standardError, data: Data("x: error: y\n".utf8)))
        continuation.finish()
        await stream.ingest(chunks)
        #expect(stream.buffer.lines.map(\.text) == ["a", "x: error: y", "b"])
        #expect(stream.buffer.lines.map(\.level) == [nil, .error, nil])
    }

    @Test func settingsFromAnEarlierVersionGetTheDefaultCap() throws {
        let settings = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        #expect(settings.logBufferMegabytes == 50)
    }
}

struct UnifiedLogFormatTests {
    @Test func readsAnEntry() {
        let line = #"{"timestamp":"2026-12-10 03:10:11.123456-0300","processImagePath":"\/a\/Runner","messageType":"Error","eventMessage":"boom\nagain"}"#
        #expect(LogFormat.ndjson.parse(line)
            == ParsedLine(text: "03:10:11.123 Runner: boom ⏎ again", level: .error))
    }

    @Test func keepsNoticesAndDropsEntriesWithoutAMessage() {
        #expect(LogFormat.ndjson.parse("Filtering the log data")?.text == "Filtering the log data")
        #expect(LogFormat.ndjson.parse(#"{"count":1,"finished":1}"#) == nil)
    }
}

@MainActor
struct LogFileTests {
    private let id = UUID()

    private func age(_ url: URL, days: Double) throws {
        try FileManager.default.setAttributes(
            [.modificationDate: Date.now.addingTimeInterval(-days * 86_400)], ofItemAtPath: url.path)
    }

    @Test func writesOnlyTheLinesAfterTheToggle() throws {
        let folder = TemporaryFolder()
        let stream = LogStream(title: "t", detail: "d", format: .plain, capacity: 1_000)
        stream.note("before")
        let url = LogFileStore.url(root: folder.path, folder: "app", id: id)
        try stream.startWriting(to: url)
        stream.note("one")
        stream.note("two")
        stream.stopWriting()
        stream.note("after")
        #expect(try String(contentsOf: url, encoding: .utf8) == "one\ntwo\n")
        // Turning it on again appends.
        try stream.startWriting(to: url)
        stream.note("three")
        #expect(try String(contentsOf: url, encoding: .utf8) == "one\ntwo\nthree\n")
        #expect(stream.buffer.lines.count == 5)
    }

    @Test func exportsWhatTheBufferHolds() throws {
        let folder = TemporaryFolder()
        let model = LogsViewModel(repository: LogRepository(settings: SettingsRepository(directory: folder.url)))
        let stream = LogStream(title: "t", detail: "d", format: .plain, capacity: 1_000)
        stream.note("one")
        stream.note("two")
        let url = folder.url.appending(path: "export.log")
        model.write(stream, to: url)
        #expect(try String(contentsOf: url, encoding: .utf8) == "one\ntwo\n")
        #expect(model.errorMessage == nil)
        model.write(stream, to: folder.url.appending(path: "missing/export.log"))
        #expect(model.errorMessage?.hasPrefix("Could not export") == true)
    }

    @Test func listsByProjectAndDeviceNewestFirst() throws {
        let folder = TemporaryFolder()
        let first = "app/\(UUID().uuidString).log"
        let second = "devices/Pixel/\(UUID().uuidString).log"
        folder.write("a", to: first)
        folder.write("bb", to: second)
        folder.write("x", to: "app/notes.log")
        folder.write("x", to: "\(UUID().uuidString).log")
        try age(folder.url.appending(path: first), days: 1)
        let files = LogFileStore.files(in: folder.path)
        #expect(files.map(\.group) == ["Pixel", "app"])
        #expect(files.map(\.isDevice) == [true, false])
        #expect(files.map(\.size) == [2, 1])
    }

    @Test func deletesOnlyItsOwnExpiredFiles() throws {
        let folder = TemporaryFolder()
        let old = "app/\(UUID().uuidString).log"
        let kept = "app/\(UUID().uuidString).log"
        let recent = "devices/Pixel/\(UUID().uuidString).log"
        for path in [old, kept, recent, "app/someone-elses.log"] { folder.write("x", to: path) }
        for path in [old, kept, "app/someone-elses.log"] { try age(folder.url.appending(path: path), days: 8) }
        try age(folder.url.appending(path: recent), days: 6)
        let deleted = LogFileStore.deleteExpired(
            in: folder.path, days: 7, keeping: [folder.url.appending(path: kept)])
        #expect(deleted == 1)
        let exists = { (path: String) in FileManager.default.fileExists(atPath: folder.url.appending(path: path).path) }
        #expect(!exists(old))
        #expect(exists(kept) && exists(recent) && exists("app/someone-elses.log"))
    }

    @Test func readsTheTailFromTheStartOfALine() throws {
        let folder = TemporaryFolder(["a.log": "first\nsecond\nthird\n"])
        let url = folder.url.appending(path: "a.log")
        #expect(try LogFileStore.tail(of: url, limit: 1_000) == ["first", "second", "third"])
        #expect(try LogFileStore.tail(of: url, limit: 9) == ["third"])
    }

    @Test func folderNamesStayInsideTheRoot() {
        #expect(LogFileStore.folderName("a/b:c") == "a-b-c")
        #expect(LogFileStore.folderName("..") == "_..")
        #expect(LogFileStore.folderName("devices") == "_devices")
    }

    @Test func savedLogcatLinesKeepTheirLevels() {
        let line = "12-10 03:18:34.114  7724  7724 E Tag: boom"
        #expect(LogFormat.file.parse(line)?.level == .error)
        #expect(LogFormat.file.parse("a b c d E f")?.level == nil)
    }

    @Test func opensAFileAndExportsABuffer() throws {
        let folder = TemporaryFolder()
        let settings = SettingsRepository(directory: folder.url)
        var updated = AppSettings()
        updated.logFolder = folder.url.appending(path: "logs").path
        _ = settings.save(updated)
        let repository = LogRepository(settings: settings)
        let model = LogsViewModel(repository: repository)
        let stream = repository.open(title: "run", detail: "d", format: .plain, fileFolder: "app")
        model.setWriting(true, for: stream)
        stream.note("hello")
        model.reloadFiles()
        #expect(model.fileGroups.map(\.title) == ["Project · app"])
        model.open(model.files.first)
        #expect(model.fileStream?.buffer.lines.map(\.text) == ["hello"])
        let target = folder.url.appending(path: "export.log")
        model.write(stream, to: target)
        #expect(try String(contentsOf: target, encoding: .utf8) == "hello\n")
    }
}

@MainActor
struct LogOwnerTests {
    @Test func theRailFollowsTheShownStreamAndKeepsItsProjectAcrossClosingAndFiles() async throws {
        let folder = TemporaryFolder()
        let projects = ProjectRepository(directory: folder.url)
        let first = try projects.add(path: TemporaryFolder().path).get()
        let second = try projects.add(path: TemporaryFolder().path).get()
        let repository = LogRepository(settings: SettingsRepository(directory: folder.url))
        let model = LogsViewModel(repository: repository, projects: projects)
        func open(_ name: String, device: String, of project: Project?) -> LogStream {
            repository.open(
                title: name, detail: device, format: .plain,
                origin: LogOrigin(projectID: project?.id, device: nil, name: name))
        }

        let older = open("debug", device: "iPhone", of: first)
        let newer = open("release", device: "iPhone", of: first)
        #expect(model.owner == .project(first.id))
        #expect(model.owners == [.project(first.id), .project(second.id)])

        // A Project without logs shows none; one without a Project adds its entry to the rail.
        model.select(.project(second.id))
        #expect(model.owner == .project(second.id) && model.selected == nil && model.streamGroups.isEmpty)
        _ = open("Device logs", device: "Pixel", of: nil)
        #expect(model.owner == .noProject && model.owners.last == .noProject)

        model.select(.project(first.id))
        #expect(model.selectedID == newer.id && model.streamGroups.map(\.title) == ["iPhone"])
        await model.close(newer)
        #expect(model.owner == .project(first.id) && model.selectedID == older.id)

        // Files stays while moving along the rail, until something asks to show a stream.
        model.tab = .files
        model.select(.project(second.id))
        #expect(model.tab == .files)
        repository.reveal(older.id)
        #expect(model.tab == .streams && model.owner == .project(first.id))
    }
}
