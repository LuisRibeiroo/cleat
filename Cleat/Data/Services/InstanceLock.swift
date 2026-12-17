import Foundation

/// A lock on a file, which the system drops when the process that holds it ends, crash included.
final class InstanceLock {
    enum Failure: Error, Equatable {
        /// Another process, or another lock, holds the file.
        case taken
        case unavailable(String)
    }

    private let descriptor: Int32

    private init(descriptor: Int32) {
        self.descriptor = descriptor
    }

    deinit {
        close(descriptor)
    }

    static func acquire(path: String) -> Result<InstanceLock, Failure> {
        // Close-on-exec: an Emulator outlives the app (ADR-0006) and must not keep the lock.
        let descriptor = open(path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        guard descriptor >= 0 else { return .failure(.unavailable(String(cString: strerror(errno)))) }
        let lock = InstanceLock(descriptor: descriptor)
        guard flock(descriptor, LOCK_EX | LOCK_NB) == 0 else {
            return .failure(errno == EWOULDBLOCK ? .taken : .unavailable(String(cString: strerror(errno))))
        }
        return .success(lock)
    }
}
