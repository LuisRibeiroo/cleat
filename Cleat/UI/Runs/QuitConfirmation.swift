import AppKit

/// An `NSAlert`, because quit can be asked for with no window open.
@MainActor
enum QuitConfirmation {
    static func confirms(stopping runs: [Run]) -> Bool {
        let alert = NSAlert()
        alert.messageText = runs.count == 1
            ? "Quit Cleat and stop 1 Run?"
            : "Quit Cleat and stop \(runs.count) Runs?"
        alert.informativeText = runs
            .map { run in [run.title, run.device?.name].compactMap { $0 }.joined(separator: " — ") }
            .joined(separator: "\n")
        alert.addButton(withTitle: "Stop and Quit").hasDestructiveAction = true
        alert.addButton(withTitle: "Cancel")
        NSApp.activate()
        return alert.runModal() == .alertFirstButtonReturn
    }
}
