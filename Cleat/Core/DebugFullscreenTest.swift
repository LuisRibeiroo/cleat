#if DEBUG
import AppKit

/// `--fullscreen-test=<folder>`: puts the main window in full screen, then writes into the
/// folder whether the floating panels of Cleat are on screen over it. The script that launched
/// the app takes the picture, since the app itself may not record the screen.
@MainActor
enum DebugFullscreenTest {
    static func run(writingTo folder: String) {
        Task {
            for _ in 0..<30 {
                if window() != nil { break }
                try? await Task.sleep(for: .seconds(1))
            }
            try? await Task.sleep(for: .seconds(2))
            let before = panels()
            // macOS does not let an app take focus by itself: the script that launched it runs `open`.
            for _ in 0..<30 where !NSApp.isActive { try? await Task.sleep(for: .seconds(1)) }
            window()?.collectionBehavior.insert(.fullScreenPrimary)
            window()?.toggleFullScreen(nil)
            try? await Task.sleep(for: .seconds(6))
            let after = panels()
            var lines = ["fullscreen: \(window()?.styleMask.contains(.fullScreen) == true)"]
            lines.append("behavior: \(window()?.collectionBehavior.rawValue ?? 0) active=\(NSApp.isActive)")
            lines += NSApp.windows.map { "nswindow \(type(of: $0)) \"\($0.title)\" visible=\($0.isVisible) mask=\($0.styleMask.rawValue)" }
            lines += before.map { "before: \($0.line)" } + after.map { "after:  \($0.line)" }
            try? lines.joined(separator: "\n").write(toFile: folder + "/fullscreen.txt", atomically: true, encoding: .utf8)
            // Long enough for the script to capture the screen, then back out of full screen.
            try? await Task.sleep(for: .seconds(12))
            window()?.toggleFullScreen(nil)
        }
    }

    private static func window() -> NSWindow? {
        NSApp.windows.first { $0.styleMask.contains(.titled) && !($0 is NSPanel) && $0.isVisible && $0.canBecomeMain }
    }

    private struct Panel {
        let line: String
        let onscreen: Bool
        let bounds: CGRect
    }

    /// The windows of this app as the window server lists them, and whether each is on screen.
    private static func panels() -> [Panel] {
        let info = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
        let pid = ProcessInfo.processInfo.processIdentifier
        return info.filter { ($0[kCGWindowOwnerPID as String] as? Int32) == pid && ($0[kCGWindowLayer as String] as? Int) == 3 }
            .map { window in
                let rect = CGRect(dictionaryRepresentation: window[kCGWindowBounds as String] as! CFDictionary) ?? .zero
                let onscreen = window[kCGWindowIsOnscreen as String] as? Bool ?? false
                let id = window[kCGWindowNumber as String] ?? 0
                return Panel(line: "panel \(id) \(rect) onscreen=\(onscreen)", onscreen: onscreen, bounds: rect)
            }
    }

}
#endif
