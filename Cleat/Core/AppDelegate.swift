import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// The adaptor creates the delegate, so the composition root hands this over here.
    static var runs: RunRepository?
    static var recordings: RecordingRepository?

    private let activationPolicy = ActivationPolicyService()

    func applicationDidFinishLaunching(_ notification: Notification) {
        LaunchOptions.current.applyAppearance()
        activationPolicy.start()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    /// Runs stop and recordings are finalized with the app; Virtual Devices keep running
    /// (ADR-0006).
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let runs = Self.runs?.active ?? []
        let isRecording = Self.recordings?.active.isEmpty == false
        guard !runs.isEmpty || isRecording else { return .terminateNow }
        if !runs.isEmpty && !QuitConfirmation.confirms(stopping: runs) { return .terminateCancel }
        Task {
            await Self.runs?.stopAll()
            await Self.recordings?.stopAll()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}
