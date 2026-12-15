import AppKit

/// The panel the menu bar item shows.
enum PopoverWindow {
    /// Closes it, after an action that moves the user elsewhere.
    @MainActor
    static func dismiss() {
        NSApp.keyWindow?.orderOut(nil)
    }
}
