import Foundation
import OSLog

/// Release builds run once: another launch shows the window of the one running and ends. Debug
/// builds do not call this, so they can run side by side.
@MainActor
enum SingleInstance {
    private static let secondLaunch = Notification.Name("io.luisribeiroo.cleat.second-launch")
    private static var lock: InstanceLock?

    static func claimOrExit(directory: URL) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        switch InstanceLock.acquire(path: directory.appending(path: "instance.lock").path(percentEncoded: false)) {
        case let .success(held):
            lock = held
        case .failure(.taken):
            DistributedNotificationCenter.default().postNotificationName(
                secondLaunch, object: nil, userInfo: nil, deliverImmediately: true)
            exit(0)
        case let .failure(.unavailable(reason)):
            // Running without the guard beats not running.
            Logger(subsystem: "dev.cleat.Cleat", category: "instance")
                .error("The instance lock is unavailable: \(reason, privacy: .public)")
        }
    }

    static func onSecondLaunch(_ show: @escaping @MainActor () -> Void) {
        _ = DistributedNotificationCenter.default().addObserver(
            forName: secondLaunch, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { show() }
        }
    }
}
