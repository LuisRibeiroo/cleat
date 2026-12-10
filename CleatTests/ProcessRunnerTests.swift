import Foundation
import Testing
@testable import Cleat

struct ProcessRunnerTests {
    private let runner = ProcessRunner()

    private func shell(_ script: String) -> ProcessRequest {
        ProcessRequest(executable: "/bin/sh", arguments: ["-c", script])
    }

    @Test func capturesBothChannelsAndExitCode() async throws {
        let output = try await runner.run(shell("echo out; echo err >&2; exit 3"), timeout: nil)
        #expect(output.text == "out\n")
        #expect(output.errorText == "err\n")
        #expect(output.exitCode == 3)
        #expect(output.diagnostic == "err")
    }

    @Test func usesWorkingDirectoryAndEnvironment() async throws {
        var request = shell("pwd; echo $CLEAT_TEST")
        request.workingDirectory = "/usr/lib"
        request.environment = ["CLEAT_TEST": "yes"]
        let output = try await runner.run(request, timeout: nil)
        #expect(output.text.lines.prefix(2) == ["/usr/lib", "yes"])
    }

    @Test func missingExecutableFailsToLaunch() async {
        await #expect(throws: ProcessError.self) {
            try await runner.run(ProcessRequest(executable: "/nope"), timeout: nil)
        }
    }

    @Test func timesOut() async {
        await #expect(throws: ProcessError.timedOut(executable: "/bin/sh")) {
            try await runner.run(shell("sleep 20"), timeout: .milliseconds(200))
        }
    }

    @Test func doesNotWaitForGrandchildHoldingThePipe() async throws {
        let start = ContinuousClock.now
        let output = try await runner.run(shell("sleep 5 & echo done"), timeout: nil)
        #expect(output.text == "done\n")
        #expect(ContinuousClock.now - start < .seconds(4))
    }

    @Test func stopKillsTheWholeProcessGroup() async throws {
        let child = try runner.spawn(shell("trap '' TERM; sleep 30 & echo $!; wait"))
        var iterator = child.output.makeAsyncIterator()
        let chunk = try #require(await iterator.next())
        let grandchild = try #require(pid_t(String(decoding: chunk.data, as: UTF8.self).trimmed))
        await child.stop(grace: .milliseconds(300))
        _ = await child.waitForExit()
        try await Task.sleep(for: .milliseconds(200))
        #expect(kill(grandchild, 0) != 0)
    }

    @Test func writesToStandardInput() async {
        let child = try? runner.spawn(shell("read line; echo got $line"))
        child?.write(Data("hello\n".utf8))
        var text = ""
        for await chunk in child!.output { text += String(decoding: chunk.data, as: UTF8.self) }
        #expect(text == "got hello\n")
    }

    @Test func detachedProcessWritesItsLogFile() async throws {
        let log = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString).path
        defer { try? FileManager.default.removeItem(atPath: log) }
        _ = try runner.spawnDetached(shell("echo detached"), logFile: log)
        try await Task.sleep(for: .milliseconds(500))
        #expect(try String(contentsOfFile: log, encoding: .utf8) == "detached\n")
    }
}
