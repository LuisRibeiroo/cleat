import AppKit

/// Keeps the Dock icon on the app's look: sand in the light theme, petrol in the dark one. The
/// icon in the bundle is the dark one, for Finder; this one follows the theme chosen in Settings.
@MainActor
final class DockIconService {
    private var observation: NSKeyValueObservation?

    func start() {
        update()
        observation = NSApp.observe(\.effectiveAppearance) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.update() }
        }
    }

    private func update() {
        let isDark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        guard let icon = NSImage(named: isDark ? "AppIconDark" : "AppIconLight") else { return }
        NSApp.applicationIconImage = icon
    }
}
