import SwiftUI

/// The app list's layout while it is read.
struct AppListSkeletonView: View {
    var body: some View {
        List(0..<6, id: \.self) { _ in
            VStack(alignment: .leading, spacing: 0) {
                Text("Application name")
                Text("com.example.application").font(.caption).monospaced().foregroundStyle(.secondary)
            }
        }
        .redacted(reason: .placeholder)
        .accessibilityLabel("Reading apps")
    }
}
