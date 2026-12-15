import Darwin
import Foundation

/// Where the answer lines of one request go. A command with one answer sends once; a stream
/// sends a line per event, and the connection closes when the handler returns.
struct AgentChannel: Sendable {
    /// Writes one line. False when the client is gone, so a stream can stop.
    @discardableResult
    func send(_ response: AgentResponse) -> Bool { write(response) }

    /// False once the client has closed its end. Polled by streams that may idle for a long time.
    var isOpen: Bool { check() }

    private let write: @Sendable (AgentResponse) -> Bool
    private let check: @Sendable () -> Bool

    init(write: @escaping @Sendable (AgentResponse) -> Bool, isOpen: @escaping @Sendable () -> Bool) {
        self.write = write
        check = isOpen
    }
}

typealias AgentHandler = @Sendable (AgentRequest, AgentChannel) async -> Void

enum AgentSocketError: Error, Equatable {
    case pathTooLong
    /// Another Cleat answers on this socket; taking it over would cut that one off.
    case inUse
    case system(String)
}

/// A Unix domain socket the command line connects to (ADR-0009). One request per connection,
/// one JSON line each way; only the user can open it (mode 0600).
final class AgentSocketServer: @unchecked Sendable {
    /// `sockaddr_un.sun_path` holds 104 bytes on macOS, with its terminator.
    static let maximumPathLength = 103
    static let maximumRequestBytes = 1_000_000
    private static let readTimeoutSeconds = 10

    let path: String
    private let handler: AgentHandler
    private let lock = NSLock()
    private var isRunning = false

    init(path: String, handler: @escaping AgentHandler) {
        self.path = path
        self.handler = handler
    }

    /// Where the socket of a data folder is. A folder deep in the temporary directory would not
    /// fit in `sun_path`, so those get a short name in `/tmp`.
    static func socketPath(in directory: URL) -> String {
        let preferred = directory.appending(path: "agent.sock").path(percentEncoded: false)
        if preferred.utf8.count <= maximumPathLength { return preferred }
        return "/tmp/cleat-agent-\(abs(directory.path(percentEncoded: false).hashValue)).sock"
    }

    func start() throws(AgentSocketError) {
        guard path.utf8.count <= Self.maximumPathLength else { throw .pathTooLong }
        let listener = try Self.listen(at: path)
        lock.withLock { isRunning = true }
        let thread = Thread { [self] in acceptLoop(listener) }
        thread.name = "Cleat agent socket"
        thread.start()
    }

    func stop() {
        lock.withLock { isRunning = false }
    }

    private var running: Bool { lock.withLock { isRunning } }

    private static func listen(at path: String) throws(AgentSocketError) -> Int32 {
        if isAnswering(at: path) { throw .inUse }
        // A file left by a Cleat that quit or crashed answers nobody, so it can go.
        unlink(path)
        let descriptor = socket(AF_UNIX, SOCK_STREAM, 0)
        guard descriptor >= 0 else { throw .system("socket: \(String(cString: strerror(errno)))") }
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutableBytes(of: &address.sun_path) { buffer in
            path.utf8CString.withUnsafeBytes { buffer.copyMemory(from: $0) }
        }
        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(descriptor, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard bound == 0, chmod(path, 0o600) == 0, Darwin.listen(descriptor, 16) == 0 else {
            let reason = String(cString: strerror(errno))
            close(descriptor)
            throw .system("\(path): \(reason)")
        }
        return descriptor
    }

    private static func isAnswering(at path: String) -> Bool {
        let descriptor = socket(AF_UNIX, SOCK_STREAM, 0)
        guard descriptor >= 0 else { return false }
        defer { close(descriptor) }
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutableBytes(of: &address.sun_path) { buffer in
            path.utf8CString.withUnsafeBytes { buffer.copyMemory(from: $0) }
        }
        return withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(descriptor, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        } == 0
    }

    /// Polls instead of blocking, so `stop()` is noticed within a quarter of a second.
    private func acceptLoop(_ listener: Int32) {
        defer {
            close(listener)
            unlink(path)
        }
        while running {
            var poller = pollfd(fd: listener, events: Int16(POLLIN), revents: 0)
            guard poll(&poller, 1, 250) > 0 else { continue }
            let client = accept(listener, nil, nil)
            guard client >= 0 else { continue }
            var noSignal: Int32 = 1
            setsockopt(client, SOL_SOCKET, SO_NOSIGPIPE, &noSignal, socklen_t(MemoryLayout<Int32>.size))
            serve(client)
        }
    }

    private func serve(_ client: Int32) {
        DispatchQueue.global(qos: .userInitiated).async { [handler] in
            let channel = Self.channel(for: client)
            guard let line = Self.readLine(from: client) else {
                close(client)
                return
            }
            guard let request = try? JSONDecoder().decode(AgentRequest.self, from: line) else {
                channel.send(.failure(.usage("The request is not a JSON line with a command.")))
                close(client)
                return
            }
            Task {
                await handler(request, channel)
                close(client)
            }
        }
    }

    private static func channel(for client: Int32) -> AgentChannel {
        let writeLock = NSLock()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes, .sortedKeys]
        return AgentChannel(
            write: { response in
                guard var data = try? encoder.encode(response) else { return false }
                data.append(0x0A)
                return writeLock.withLock { writeAll(data, to: client) }
            },
            isOpen: { isConnected(client) })
    }

    /// A peek that returns 0 bytes means the other end closed; no data yet means it is still there.
    private static func isConnected(_ client: Int32) -> Bool {
        var byte: UInt8 = 0
        let count = recv(client, &byte, 1, MSG_PEEK | MSG_DONTWAIT)
        return count != 0 && !(count < 0 && errno != EAGAIN && errno != EWOULDBLOCK)
    }

    /// Up to the first newline; nil if the client sends nothing in time or too much.
    private static func readLine(from client: Int32) -> Data? {
        var timeout = timeval(tv_sec: readTimeoutSeconds, tv_usec: 0)
        setsockopt(client, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        var data = Data()
        var chunk = [UInt8](repeating: 0, count: 4096)
        while data.count < maximumRequestBytes {
            let count = read(client, &chunk, chunk.count)
            guard count > 0 else { return nil }
            data.append(contentsOf: chunk[0..<count])
            if let newline = data.firstIndex(of: 0x0A) { return data.prefix(upTo: newline) }
        }
        return nil
    }

    private static func writeAll(_ data: Data, to client: Int32) -> Bool {
        data.withUnsafeBytes { buffer in
            var offset = 0
            while offset < buffer.count {
                let written = write(client, buffer.baseAddress!.advanced(by: offset), buffer.count - offset)
                guard written > 0 else { return false }
                offset += written
            }
            return true
        }
    }
}
