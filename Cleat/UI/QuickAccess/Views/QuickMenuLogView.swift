import SwiftUI

/// The log of what the menu is about: its last lines; with none to show, a button to open the
/// log at full width; and with no log in the Project's history at all, nothing.
struct QuickMenuLogView: View {
    let model: QuickAccessViewModel

    var body: some View {
        let lines = model.logPreview
        if !lines.isEmpty {
            QuickMenuLogPreviewView(lines: lines) { model.showLog() }
        } else if model.hasLogHistory {
            QuickMenuRowView(title: "Show Log", systemImage: "text.alignleft") { model.showLog() }
        }
    }
}
