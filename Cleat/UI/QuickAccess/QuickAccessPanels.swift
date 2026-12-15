import AppKit

/// The window levels of the quick access panels.
///
/// `.floating` is shared with the always-on-top windows of other apps (Simulator's "Keep on
/// top", previews, picture in picture), and within a level the window ordered front last wins,
/// so the handle ended up behind them and could not be clicked. The panels sit above the
/// overlay level that utilities draw on, and the menu above the handle.
enum PanelLevel {
    static let handle = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.overlayWindow)) + 1)
    static let menu = NSWindow.Level(rawValue: handle.rawValue + 1)
}

/// A panel that floats over every app and Space, including full-screen ones, without taking
/// focus from the app being worked in.
class FloatingPanel: NSPanel {
    init(level: NSWindow.Level) {
        super.init(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        self.level = level
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovable = false
        // Never a candidate for window tiling, whatever the system setting is.
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .fullScreenDisallowsTiling, .stationary, .ignoresCycle]
    }

    override var canBecomeMain: Bool { false }
}

/// The floating Cleat itself. It never takes the keyboard.
final class HandlePanel: FloatingPanel {
    init() { super.init(level: PanelLevel.handle) }

    override var canBecomeKey: Bool { false }
}

/// The quick menu. It takes the keyboard (not the app's focus) so Esc can close it.
final class QuickMenuPanel: FloatingPanel {
    var onCancel: () -> Void = {}

    init() {
        super.init(level: PanelLevel.menu)
        hasShadow = true
    }

    override var canBecomeKey: Bool { true }

    override func cancelOperation(_ sender: Any?) { onCancel() }
}
