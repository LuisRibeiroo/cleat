import Foundation
import Testing
@testable import Cleat

struct LogQueryTests {
    private let lines: [LogLine] = [
        LogLine(id: 10, text: "boot", level: .info), LogLine(id: 11, text: "plain output", level: nil),
        LogLine(id: 12, text: "Reloaded in 0.4 s", level: .info), LogLine(id: 13, text: "disk almost full", level: .warning),
        LogLine(id: 14, text: "crash at 3", level: .error), LogLine(id: 15, text: "Reloaded in 0.2 s", level: .info),
    ]

    private func query(level: String? = nil, grep: String? = nil) throws -> LogQuery {
        try LogQuery.make(level: level, grep: grep).get()
    }

    @Test func theLastLinesAreFilteredByLevelAndRegex() throws {
        #expect(try query().last(2, of: lines[...]).map(\.id) == [14, 15])
        #expect(try query(level: "warn").last(10, of: lines[...]).map(\.id) == [13, 14])
        #expect(try query(level: "info", grep: "Reloaded").last(10, of: lines[...]).map(\.id) == [12, 15])
    }

    @Test func afterReturnsOnlyWhatCameLater() throws {
        #expect(try query().after(13, in: lines[...]).map(\.id) == [14, 15])
        #expect(try query(grep: "Reloaded").after(12, in: lines[...]).map(\.id) == [15])
    }

    @Test func badInputIsAUsageError() {
        guard case let .failure(error) = LogQuery.make(level: nil, grep: "(") else {
            Issue.record("expected a failure")
            return
        }
        #expect(error.code == .usage && error.next?.contains("cleat logs") == true)
    }

    @Test func theExitCodeOfARunIsItsOwnResult() {
        #expect(RunState.running.agentExit == 0)
        #expect(RunState.stopped(exitCode: nil).agentExit == 0)
        #expect(RunState.failed(message: "x", exitCode: nil).agentExit == 1)
    }
}
