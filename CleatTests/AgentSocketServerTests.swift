import Darwin
import Foundation
import Testing
@testable import Cleat

/// The server with a plain socket client, the way `cleat` talks to it.
struct AgentSocketServerTests {
    private func shortPath() -> String { "/tmp/cleat-test-\(UUID().uuidString.prefix(8)).sock" }

    private func exchange(_ line: String, at path: String) -> String? {
        let descriptor = socket(AF_UNIX, SOCK_STREAM, 0)
        defer { close(descriptor) }
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutableBytes(of: &address.sun_path) { buffer in
            path.utf8CString.withUnsafeBytes { buffer.copyMemory(from: $0) }
        }
        let connected = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(descriptor, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard connected == 0 else { return nil }
        var timeout = timeval(tv_sec: 5, tv_usec: 0)
        setsockopt(descriptor, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        let bytes = Array((line + "\n").utf8)
        _ = write(descriptor, bytes, bytes.count)
        var data = Data()
        var chunk = [UInt8](repeating: 0, count: 4096)
        while true {
            let count = read(descriptor, &chunk, chunk.count)
            guard count > 0 else { break }
            data.append(contentsOf: chunk[0..<count])
        }
        return String(decoding: data, as: UTF8.self)
    }

    private func echoServer(at path: String) throws -> AgentSocketServer {
        let server = AgentSocketServer(path: path) { request, channel in
            channel.send(.success(["echo": .string(request.command)], id: request.id))
        }
        try server.start()
        return server
    }

    @Test func answersARequestWithOneJSONLine() throws {
        let path = shortPath()
        let server = try echoServer(at: path)
        defer { server.stop() }
        let answer = try #require(exchange(#"{"id":"9","command":"hello"}"#, at: path))
        #expect(answer.hasSuffix("\n"))
        #expect(answer.contains(#""echo":"hello""#))
        #expect(answer.contains(#""exit":0"#))
    }

    @Test func refusesALineThatIsNotARequest() throws {
        let path = shortPath()
        let server = try echoServer(at: path)
        defer { server.stop() }
        let answer = try #require(exchange("not json", at: path))
        #expect(answer.contains(#""exit":2"#))
    }

    @Test func onlyTheUserCanOpenTheSocket() throws {
        let path = shortPath()
        let server = try echoServer(at: path)
        defer { server.stop() }
        var info = stat()
        #expect(stat(path, &info) == 0)
        #expect(info.st_mode & 0o777 == 0o600)
    }

    @Test func aPathThatDoesNotFitIsRefused() {
        let server = AgentSocketServer(path: "/tmp/" + String(repeating: "x", count: 120)) { _, _ in }
        #expect(throws: AgentSocketError.pathTooLong) { try server.start() }
    }

    @Test func aLongDataFolderGetsAShortSocketPath() {
        let folder = URL(filePath: "/tmp/" + String(repeating: "deep/", count: 30))
        #expect(AgentSocketServer.socketPath(in: folder).utf8.count <= AgentSocketServer.maximumPathLength)
        #expect(AgentSocketServer.socketPath(in: URL(filePath: "/tmp/data")) == "/tmp/data/agent.sock")
    }

    @Test func stopRemovesTheSocket() async throws {
        let path = shortPath()
        let server = try echoServer(at: path)
        server.stop()
        for _ in 0..<40 where FileManager.default.fileExists(atPath: path) { try await Task.sleep(for: .milliseconds(100)) }
        #expect(!FileManager.default.fileExists(atPath: path))
    }

    private actor Flag {
        private(set) var isSet = false
        func set() { isSet = true }
    }

    @Test func aStreamNoticesWhenTheClientCloses() async throws {
        let path = shortPath()
        let ended = Flag()
        let server = AgentSocketServer(path: path) { _, channel in
            while channel.isOpen { try? await Task.sleep(for: .milliseconds(50)) }
            await ended.set()
        }
        try server.start()
        defer { server.stop() }
        let descriptor = socket(AF_UNIX, SOCK_STREAM, 0)
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutableBytes(of: &address.sun_path) { buffer in
            path.utf8CString.withUnsafeBytes { buffer.copyMemory(from: $0) }
        }
        let connected = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(descriptor, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        #expect(connected == 0)
        let request = Array(#"{"command":"logs.follow"}"#.utf8 + [0x0A])
        _ = write(descriptor, request, request.count)
        try await Task.sleep(for: .milliseconds(300))
        #expect(await !ended.isSet)
        close(descriptor)
        for _ in 0..<40 where await !ended.isSet { try await Task.sleep(for: .milliseconds(100)) }
        #expect(await ended.isSet)
    }

    @Test func aSecondServerDoesNotTakeOverASocketThatAnswers() throws {
        let path = shortPath()
        let first = try echoServer(at: path)
        defer { first.stop() }
        let second = AgentSocketServer(path: path) { _, _ in }
        #expect(throws: AgentSocketError.inUse) { try second.start() }
        #expect(exchange(#"{"command":"still-here"}"#, at: path)?.contains("still-here") == true)
    }

    @Test func aFileLeftByAQuitCleatIsReplaced() throws {
        let path = shortPath()
        FileManager.default.createFile(atPath: path, contents: Data())
        let server = try echoServer(at: path)
        defer { server.stop() }
        #expect(exchange(#"{"command":"hi"}"#, at: path)?.contains("hi") == true)
    }
}
