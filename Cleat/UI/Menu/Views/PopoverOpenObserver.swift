import AppKit
import SwiftUI

/// Calls back each time the popover's window becomes key, that is, each time it opens. A
/// `MenuBarExtra` window keeps its view alive between openings, so `onAppear` runs once.
struct PopoverOpenObserver: NSViewRepresentable {
    let onOpen: @MainActor () -> Void

    func makeNSView(context: Context) -> ObserverView {
        ObserverView(onOpen: onOpen)
    }

    func updateNSView(_ view: ObserverView, context: Context) {
        view.onOpen = onOpen
    }

    final class ObserverView: NSView {
        var onOpen: @MainActor () -> Void
        private var token: (any NSObjectProtocol)?

        init(onOpen: @escaping @MainActor () -> Void) {
            self.onOpen = onOpen
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        override func viewDidMoveToWindow() {
            token = nil
            guard let window else { return }
            token = NotificationCenter.default.addObserver(
                forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.onOpen() }
            }
            MainActor.assumeIsolated { onOpen() }
        }
    }
}
