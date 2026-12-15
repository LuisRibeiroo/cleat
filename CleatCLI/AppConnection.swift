import Darwin
import Foundation

enum ConnectionError: Error {
    case notRunning(String)
    case noAnswer(seconds: Int)
    case badAnswer
    case launchFailed(String)

    var message: String {
        switch self {
        case let .notRunning(path): "Cleat is not running (no socket at \(path)). Open it, or drop --no-launch."
        case let .noAnswer(seconds): "Cleat did not answer within \(seconds) s."
        case .badAnswer: "Cleat sent an answer that is not JSON. Is the app older than this command?"
        case let .launchFailed(reason): "Could not open Cleat: \(reason)"
        }
    }
}

/// One request to the running app over its Unix socket: a JSON line out, a JSON line back.
struct AppConnection {
    let options: GlobalOptions
    private static let launchWait = 15.0

    func send(command: String, arguments: [String: Any], listenSeconds: Int) throws(ConnectionError) -> Reply {
        let descriptor = try connect()
        defer { close(descriptor) }
        let request: [String: Any] = ["id": "1", "command": command, "args": arguments]
        guard var data = try? JSONSerialization.data(withJSONObject: request) else { throw .badAnswer }
        data.append(0x0A)
        guard Self.writeAll(data, to: descriptor) else { throw .notRunning(options.socketPath) }
        return try readReply(from: descriptor, seconds: listenSeconds)
    }

    /// A command that answers with many lines, such as `logs --follow`. Each line goes to `handle`
    /// as it arrives; the result is the exit code of the last one. `silenceSeconds` is how long the
    /// app may say nothing before this gives up; 0 waits for ever.
    func stream(command: String, arguments: [String: Any], silenceSeconds: Int, handle: (Reply) -> Void) throws(ConnectionError) -> Int32 {
        let descriptor = try connect()
        defer { close(descriptor) }
        let request: [String: Any] = ["id": "1", "command": command, "args": arguments]
        guard var data = try? JSONSerialization.data(withJSONObject: request) else { throw .badAnswer }
        data.append(0x0A)
        guard Self.writeAll(data, to: descriptor) else { throw .notRunning(options.socketPath) }
        var timeout = timeval(tv_sec: silenceSeconds, tv_usec: 0)
        setsockopt(descriptor, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        var pending = Data()
        var last: Reply?
        var chunk = [UInt8](repeating: 0, count: 8192)
        while true {
            let count = read(descriptor, &chunk, chunk.count)
            if count < 0, errno == EAGAIN || errno == EWOULDBLOCK { throw .noAnswer(seconds: silenceSeconds) }
            guard count > 0 else { break }
            pending.append(contentsOf: chunk[0..<count])
            while let newline = pending.firstIndex(of: 0x0A) {
                let line = pending.prefix(upTo: newline)
                pending.removeSubrange(...newline)
                guard let reply = Reply(line: Data(line)) else { throw .badAnswer }
                last = reply
                handle(reply)
            }
        }
        guard let last else { throw .badAnswer }
        return last.exit
    }

    /// Connects, opening the app in the menu bar first when it is not running.
    private func connect() throws(ConnectionError) -> Int32 {
        if let descriptor = Self.open(options.socketPath) { return descriptor }
        guard !options.noLaunch else { throw .notRunning(options.socketPath) }
        try AppLauncher.launch()
        let deadline = Date().addingTimeInterval(Self.launchWait)
        while Date() < deadline {
            if let descriptor = Self.open(options.socketPath) { return descriptor }
            usleep(250_000)
        }
        throw .notRunning(options.socketPath)
    }

    private func readReply(from descriptor: Int32, seconds: Int) throws(ConnectionError) -> Reply {
        var timeout = timeval(tv_sec: seconds, tv_usec: 0)
        setsockopt(descriptor, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        var data = Data()
        var chunk = [UInt8](repeating: 0, count: 8192)
        while true {
            let count = read(descriptor, &chunk, chunk.count)
            if count < 0, errno == EAGAIN || errno == EWOULDBLOCK { throw .noAnswer(seconds: seconds) }
            guard count > 0 else { break }
            data.append(contentsOf: chunk[0..<count])
        }
        guard let newline = data.firstIndex(of: 0x0A) ?? (data.isEmpty ? nil : data.endIndex),
              let reply = Reply(line: data.prefix(upTo: newline)) else { throw .badAnswer }
        return reply
    }

    private static func open(_ path: String) -> Int32? {
        let descriptor = socket(AF_UNIX, SOCK_STREAM, 0)
        guard descriptor >= 0 else { return nil }
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        guard path.utf8.count < MemoryLayout.size(ofValue: address.sun_path) else {
            close(descriptor)
            return nil
        }
        withUnsafeMutableBytes(of: &address.sun_path) { buffer in
            path.utf8CString.withUnsafeBytes { buffer.copyMemory(from: $0) }
        }
        let connected = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.connect(descriptor, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard connected == 0 else {
            close(descriptor)
            return nil
        }
        var noSignal: Int32 = 1
        setsockopt(descriptor, SOL_SOCKET, SO_NOSIGPIPE, &noSignal, socklen_t(MemoryLayout<Int32>.size))
        return descriptor
    }

    private static func writeAll(_ data: Data, to descriptor: Int32) -> Bool {
        data.withUnsafeBytes { buffer in
            var offset = 0
            while offset < buffer.count {
                let written = write(descriptor, buffer.baseAddress!.advanced(by: offset), buffer.count - offset)
                guard written > 0 else { return false }
                offset += written
            }
            return true
        }
    }
}
