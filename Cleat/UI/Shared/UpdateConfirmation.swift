import AppKit

/// `NSAlert`s for an update, because it can be offered with no window open.
@MainActor
enum UpdateConfirmation {
    static func confirms(_ update: AvailableUpdate, stopping runs: [Run]) -> Bool {
        let alert = NSAlert()
        alert.messageText = "Update Cleat to \(update.version)?"
        var text = "Cleat quits to install it, and opens again."
        if !runs.isEmpty {
            let names = runs.map { [$0.title, $0.device?.name].compactMap { $0 }.joined(separator: " — ") }
            text += "\n\nThese Runs stop:\n" + names.joined(separator: "\n")
        }
        alert.informativeText = text
        alert.addButton(withTitle: runs.isEmpty ? "Update and Restart" : "Stop Runs and Update")
            .hasDestructiveAction = !runs.isEmpty
        alert.addButton(withTitle: "Later")
        NSApp.activate()
        return alert.runModal() == .alertFirstButtonReturn
    }

    /// Homebrew owns the app, so the update is its to make.
    static func showsHomebrewCommand(for update: AvailableUpdate) {
        let alert = NSAlert()
        alert.messageText = "Cleat \(update.version) is available"
        alert.informativeText = "This copy was installed by Homebrew, which updates it:\n\(InstallSource.homebrewCommand)"
        alert.addButton(withTitle: "Copy Command")
        alert.addButton(withTitle: "Later")
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn { ClipboardService.copy(InstallSource.homebrewCommand) }
    }

    static func report(_ error: UpdateError) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Cleat was not updated"
        alert.informativeText = error.localizedDescription
        NSApp.activate()
        alert.runModal()
    }
}
