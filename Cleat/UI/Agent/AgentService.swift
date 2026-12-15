import Foundation
import OSLog

/// The command line's door into the app: the socket, and the router that answers on it.
@MainActor
final class AgentService {
    private let server: AgentSocketServer
    private let logger = Logger(subsystem: "dev.cleat.Cleat", category: "agent")

    init(router: AgentCommandRouter, socketPath: String) {
        self.router = router
        server = AgentSocketServer(path: socketPath) { request, channel in
            await router.handle(request, channel: channel)
        }
    }

    private let router: AgentCommandRouter

    var socketPath: String { server.path }

    /// What `cleat open` calls, once the window and Settings scenes can be opened.
    var windows: AgentWindowActions {
        get { router.windows }
        set { router.windows = newValue }
    }

    /// Without the socket the app still works for the user; only `cleat` cannot reach it, so the
    /// failure is logged, not shown.
    func start() {
        do {
            try server.start()
        } catch {
            logger.error("The agent socket did not start: \(String(describing: error), privacy: .public)")
        }
    }

    func stop() {
        server.stop()
        unlink(server.path)
    }
}
