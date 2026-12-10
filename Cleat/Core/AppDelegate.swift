import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// The adaptor creates the delegate, so the composition root hands this over here.
    static var runs: RunRepository?

    private let activationPolicy = ActivationPolicyService()

    func applicationDidFinishLaunching(_ notification: Notification) {
        LaunchOptions.current.applyAppearance()
        activationPolicy.start()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    /// Runs stop with the app; Virtual Devices keep running (ADR-0006).
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let runs = Self.runs, !runs.active.isEmpty else { return .terminateNow }
        guard QuitConfirmation.confirms(stopping: runs.active) else { return .terminateCancel }
        Task {
            await runs.stopAll()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}
