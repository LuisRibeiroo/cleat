import AppKit
import SwiftUI

/// The lines of a Log Stream in an `NSTableView`. At a full Log Buffer SwiftUI's `List`
/// takes about ten times longer per update (measured for US-029).
struct LogTableView: NSViewRepresentable {
    let stream: LogStream
    let revision: Int
    let filter: LogViewport.Filter
    let display: LogDisplay
    @Binding var isFollowing: Bool

    func makeCoordinator() -> LogTableCoordinator {
        LogTableCoordinator()
    }

    func makeNSView(context: Context) -> NSScrollView {
        context.coordinator.makeScrollView()
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.onFollowChange = { isFollowing = $0 }
        context.coordinator.update(
            stream: stream, revision: revision, filter: filter, display: display, follow: isFollowing)
    }
}
