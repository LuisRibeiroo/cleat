import AppKit

/// Shows the Dock icon only while a window is open (US-001).
@MainActor
final class ActivationPolicyService {
    private var observers: [NSObjectProtocol] = []

    func start() {
        observe(NSWindow.didBecomeKeyNotification) { [weak self] in self?.update(closing: nil) }
        observers.append(NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification, object: nil, queue: .main
        ) { [weak self] notification in
            let closing = (notification.object as AnyObject?).map(ObjectIdentifier.init)
            MainActor.assumeIsolated { self?.update(closing: closing) }
        })
        update(closing: nil)
    }

    private func observe(_ name: Notification.Name, action: @escaping @MainActor () -> Void) {
        observers.append(NotificationCenter.default.addObserver(
            forName: name, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { action() }
        })
    }

    private func update(closing: ObjectIdentifier?) {
        let hasWindow = NSApp.windows.contains { window in
            ObjectIdentifier(window) != closing
                && window.styleMask.contains(.titled)
                && (window.isVisible || window.isMiniaturized)
        }
        let policy: NSApplication.ActivationPolicy = hasWindow ? .regular : .accessory
        guard NSApp.activationPolicy() != policy else { return }
        NSApp.setActivationPolicy(policy)
        if hasWindow { NSApp.activate() }
    }
}
