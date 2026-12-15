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

    @Test func noFilterKeepsEveryLineAndTheLastNAreOldestFirst() throws {
        let all = try query()
        #expect(all.last(100, of: lines[...]).count == 6)
        #expect(all.last(2, of: lines[...]).map(\.id) == [14, 15])
        #expect(all.last(0, of: lines[...]).isEmpty)
        #expect(all.last(-3, of: lines[...]).isEmpty)
        #expect(all.last(5, of: []).isEmpty)
    }

    @Test func aLevelKeepsThatLevelAndAboveAndDropsLinesWithoutOne() throws {
        #expect(try query(level: "warning").last(10, of: lines[...]).map(\.id) == [13, 14])
        #expect(try query(level: "WARN").last(10, of: lines[...]).map(\.id) == [13, 14])
        #expect(try query(level: "info").last(10, of: lines[...]).map(\.id) == [10, 12, 13, 14, 15])
    }

    @Test func aRegexKeepsTheLinesThatMatch() throws {
        #expect(try query(grep: "Reloaded in").last(10, of: lines[...]).map(\.id) == [12, 15])
        #expect(try query(grep: "^crash").last(10, of: lines[...]).map(\.id) == [14])
        #expect(try query(level: "info", grep: "Reloaded").last(1, of: lines[...]).map(\.id) == [15])
    }

    @Test func afterReturnsOnlyWhatCameLater() throws {
        let all = try query()
        #expect(all.after(13, in: lines[...]).map(\.id) == [14, 15])
        #expect(all.after(15, in: lines[...]).isEmpty)
        #expect(all.after(-1, in: lines[...]).count == 6)
        #expect(try query(grep: "Reloaded").after(12, in: lines[...]).map(\.id) == [15])
    }

    @Test func badInputIsAUsageErrorWithTheWayOut() {
        guard case let .failure(level) = LogQuery.make(level: "loud", grep: nil),
              case let .failure(regex) = LogQuery.make(level: nil, grep: "(")
        else {
            Issue.record("expected failures")
            return
        }
        #expect(level.code == .usage)
        #expect(regex.code == .usage)
        #expect(regex.next?.contains("cleat logs") == true)
    }

    @Test func theExitCodeOfARunIsItsOwnResult() {
        #expect(RunState.running.agentExit == 0)
        #expect(RunState.stopped(exitCode: nil).agentExit == 0)
        #expect(RunState.stopped(exitCode: 0).agentExit == 0)
        #expect(RunState.stopped(exitCode: 2).agentExit == 1)
        #expect(RunState.failed(message: "x", exitCode: nil).agentExit == 1)
    }
}
