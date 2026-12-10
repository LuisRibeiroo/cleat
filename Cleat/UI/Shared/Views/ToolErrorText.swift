import SwiftUI

/// A tool's own error text.
struct ToolErrorText: View {
    let error: ToolError

    var body: some View {
        Label(error.localizedDescription, systemImage: "xmark.octagon.fill")
            .foregroundStyle(StateStyle.failed)
            .textSelection(.enabled)
            .lineLimit(8)
    }
}
