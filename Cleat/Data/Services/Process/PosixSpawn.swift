import Foundation

/// Thin wrapper over `posix_spawn`. `Foundation.Process` cannot put a child in its own
/// process group, which stopping a Run (US-023) and detaching an Emulator (US-005) need.
enum PosixSpawn {
    enum Grouping {
        /// Own process group, still a child of Cleat.
        case ownGroup
        /// Own session, so it survives Cleat (ADR-0006).
        case detached
    }

    /// Where the child's stdin, stdout and stderr go.
    enum Streams {
        case descriptors(input: Int32, output: Int32, error: Int32)
        case logFile(String)
    }

    static func spawn(_ request: ProcessRequest, grouping: Grouping, streams: Streams) throws(ProcessError) -> pid_t {
        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        connect(streams, to: &actions)
        if let directory = request.workingDirectory {
            posix_spawn_file_actions_addchdir(&actions, directory)
        }

        var attributes: posix_spawnattr_t?
        posix_spawnattr_init(&attributes)
        defer { posix_spawnattr_destroy(&attributes) }
        configure(&attributes, grouping: grouping)

        let arguments = ([request.executable] + request.arguments).map { strdup($0) } + [nil]
        let environment = request.environment.map { strdup("\($0.key)=\($0.value)") } + [nil]
        defer { (arguments + environment).forEach { free($0) } }

        var pid: pid_t = 0
        let status = posix_spawn(&pid, request.executable, &actions, &attributes, arguments, environment)
        guard status == 0 else {
            throw .launchFailed(executable: request.executable, reason: String(cString: strerror(status)))
        }
        return pid
    }

    private static func connect(_ streams: Streams, to actions: inout posix_spawn_file_actions_t?) {
        switch streams {
        case let .descriptors(input, output, error):
            posix_spawn_file_actions_adddup2(&actions, input, STDIN_FILENO)
            posix_spawn_file_actions_adddup2(&actions, output, STDOUT_FILENO)
            posix_spawn_file_actions_adddup2(&actions, error, STDERR_FILENO)
        case let .logFile(path):
            posix_spawn_file_actions_addopen(&actions, STDIN_FILENO, "/dev/null", O_RDONLY, 0)
            posix_spawn_file_actions_addopen(&actions, STDOUT_FILENO, path, O_WRONLY | O_CREAT | O_TRUNC, 0o600)
            posix_spawn_file_actions_adddup2(&actions, STDOUT_FILENO, STDERR_FILENO)
        }
    }

    private static func configure(_ attributes: inout posix_spawnattr_t?, grouping: Grouping) {
        var flags = POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETSIGDEF | POSIX_SPAWN_SETSIGMASK
        switch grouping {
        case .ownGroup:
            flags |= POSIX_SPAWN_SETPGROUP
            posix_spawnattr_setpgroup(&attributes, 0)
        case .detached:
            flags |= POSIX_SPAWN_SETSID
        }
        var allSignals = sigset_t()
        sigfillset(&allSignals)
        posix_spawnattr_setsigdefault(&attributes, &allSignals)
        var noSignals = sigset_t()
        sigemptyset(&noSignals)
        posix_spawnattr_setsigmask(&attributes, &noSignals)
        posix_spawnattr_setflags(&attributes, Int16(flags))
    }

    /// Blocks until the child exits. A signalled child reports 128 + signal, as shells do.
    static func waitForExit(of pid: pid_t) -> Int32 {
        var status: Int32 = 0
        while waitpid(pid, &status, 0) == -1 {
            guard errno == EINTR else { return -1 }
        }
        let signal = status & 0x7f
        return signal == 0 ? (status >> 8) & 0xff : 128 + signal
    }
}
