import SwiftUI

struct LogsView: View {
    var body: some View {
        ContentUnavailableView(
            "No Log Streams",
            systemImage: "text.alignleft",
            description: Text("Start a Run or attach to a Device to read its logs.")
        )
    }
}
