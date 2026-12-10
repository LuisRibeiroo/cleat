import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let activationPolicy = ActivationPolicyService()

    func applicationDidFinishLaunching(_ notification: Notification) {
        LaunchOptions.current.applyAppearance()
        activationPolicy.start()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
