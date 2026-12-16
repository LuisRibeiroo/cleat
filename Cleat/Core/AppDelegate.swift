import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// The adaptor creates the delegate, so the composition root hands this over here.
    static var runs: RunRepository?
    static var recordings: RecordingRepository?
    static var deviceLogs: DeviceLogRepository?
    static var preferences: PreferencesViewModel?
    static var quickAccess: QuickAccessController?
    static var agent: AgentService?
    /// Set once the user agreed to stop the Runs for an update, so quitting does not ask again.
    static var isInstallingUpdate = false

    private let activationPolicy = ActivationPolicyService()
    private let dockIcon = DockIconService()

    func applicationDidFinishLaunching(_ notification: Notification) {
        Self.preferences?.applyAppearance()
        // A debug launch argument wins over the saved look.
        LaunchOptions.current.applyAppearance()
        dockIcon.start()
        Self.quickAccess?.start()
        Self.agent?.start()
        activationPolicy.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        Self.agent?.stop()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    /// Runs stop and recordings are finalized with the app; Virtual Devices keep running
    /// (ADR-0006).
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let runs = Self.runs?.active ?? []
        let isRecording = Self.recordings?.active.isEmpty == false
        // Log sources are always stopped, so no `log stream` is left on a Simulator.
        if !runs.isEmpty && !Self.isInstallingUpdate && !QuitConfirmation.confirms(stopping: runs) { return .terminateCancel }
        guard !runs.isEmpty || isRecording || Self.deviceLogs?.isStreaming == true else { return .terminateNow }
        Task {
            await Self.deviceLogs?.stopAll()
            await Self.runs?.stopAll()
            await Self.recordings?.stopAll()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}
