import Foundation

protocol RunningProcess: AnyObject, Sendable {
    var pid: pid_t { get }
    /// Output as it arrives. Finishes once both pipes close.
    var output: AsyncStream<OutputChunk> { get }
    func write(_ data: Data)
    func closeInput()
    func interrupt()
    /// SIGTERM to the process group, then SIGKILL after `grace`.
    func stop(grace: Duration) async
    func waitForExit() async -> Int32
}

/// A child in its own process group. All mutable state is confined to `queue`.
final class ChildProcess: RunningProcess, @unchecked Sendable {
    /// How long a grandchild may keep a pipe open after the child exited (the adb server does).
    private static let drainGrace: DispatchTimeInterval = .seconds(1)
    private static let readSize = 64 * 1024
    private static let pollInterval: Duration = .milliseconds(50)

    let pid: pid_t
    let output: AsyncStream<OutputChunk>
    private let continuation: AsyncStream<OutputChunk>.Continuation
    private let queue = DispatchQueue(label: "io.luisribeiroo.cleat.process")
    private var readers: [Int32: any DispatchSourceRead] = [:]
    private var input: Int32?
    private var exitCode: Int32?
    private var waiters: [CheckedContinuation<Int32, Never>] = []

    private init(pid: pid_t, input: Int32) {
        self.pid = pid
        self.input = input
        (output, continuation) = AsyncStream.makeStream(of: OutputChunk.self)
    }

    static func spawn(_ request: ProcessRequest) throws(ProcessError) -> ChildProcess {
        signal(SIGPIPE, SIG_IGN)
        let input = makePipe(), output = makePipe(), errors = makePipe()
        let childEnds = [input.read, output.write, errors.write]
        defer { childEnds.forEach { close($0) } }
        do {
            let pid = try PosixSpawn.spawn(
                request, grouping: .ownGroup,
                streams: .descriptors(input: input.read, output: output.write, error: errors.write))
            let child = ChildProcess(pid: pid, input: input.write)
            child.queue.sync {
                child.read(output.read, as: .standardOutput)
                child.read(errors.read, as: .standardError)
            }
            child.watchExit()
            return child
        } catch {
            [input.write, output.read, errors.read].forEach { close($0) }
            throw error
        }
    }

    private static func makePipe() -> (read: Int32, write: Int32) {
        var descriptors: [Int32] = [-1, -1]
        pipe(&descriptors)
        descriptors.forEach { _ = fcntl($0, F_SETFD, FD_CLOEXEC) }
        return (descriptors[0], descriptors[1])
    }

    private func read(_ descriptor: Int32, as channel: OutputChannel) {
        _ = fcntl(descriptor, F_SETFL, O_NONBLOCK)
        let source = DispatchSource.makeReadSource(fileDescriptor: descriptor, queue: queue)
        source.setEventHandler { [weak self] in self?.drain(descriptor, as: channel) }
        source.setCancelHandler { close(descriptor) }
        readers[descriptor] = source
        source.activate()
    }

    private func drain(_ descriptor: Int32, as channel: OutputChannel) {
        var buffer = [UInt8](repeating: 0, count: Self.readSize)
        while readers[descriptor] != nil {
            let count = Darwin.read(descriptor, &buffer, buffer.count)
            if count > 0 {
                continuation.yield(OutputChunk(channel: channel, data: Data(buffer[0..<count])))
            } else if count == -1 && (errno == EAGAIN || errno == EINTR) {
                return
            } else {
                closeReader(descriptor)
            }
        }
    }

    private func closeReader(_ descriptor: Int32) {
        readers.removeValue(forKey: descriptor)?.cancel()
        if readers.isEmpty { continuation.finish() }
    }

    // The thread keeps the process object alive until the child is reaped.
    private func watchExit() {
        Thread.detachNewThread { [self] in
            let code = PosixSpawn.waitForExit(of: pid)
            queue.async { self.didExit(code) }
        }
    }

    private func didExit(_ code: Int32) {
        exitCode = code
        waiters.forEach { $0.resume(returning: code) }
        waiters = []
        closeInputNow()
        queue.asyncAfter(deadline: .now() + Self.drainGrace) { [self] in
            readers.keys.forEach { descriptor in
                drain(descriptor, as: .standardOutput)
                closeReader(descriptor)
            }
        }
    }

    func write(_ data: Data) {
        queue.async { [self] in
            guard let input else { return }
            data.withUnsafeBytes { bytes in
                var offset = 0
                while offset < bytes.count {
                    let written = Darwin.write(input, bytes.baseAddress! + offset, bytes.count - offset)
                    if written <= 0 { return }
                    offset += written
                }
            }
        }
    }

    func closeInput() {
        queue.async { self.closeInputNow() }
    }

    private func closeInputNow() {
        guard let input else { return }
        close(input)
        self.input = nil
    }

    private var isGroupAlive: Bool { killpg(pid, 0) == 0 }

    func interrupt() {
        killpg(pid, SIGINT)
    }

    func stop(grace: Duration) async {
        guard isGroupAlive else { return }
        killpg(pid, SIGTERM)
        let deadline = ContinuousClock.now + grace
        while isGroupAlive, ContinuousClock.now < deadline {
            // A cancelled sleep must not skip the grace period.
            await Task.detached { try? await Task.sleep(for: Self.pollInterval) }.value
        }
        if isGroupAlive { killpg(pid, SIGKILL) }
    }

    func waitForExit() async -> Int32 {
        await withCheckedContinuation { waiter in
            queue.async { [self] in
                if let exitCode {
                    waiter.resume(returning: exitCode)
                } else {
                    waiters.append(waiter)
                }
            }
        }
    }
}
