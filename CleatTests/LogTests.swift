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
