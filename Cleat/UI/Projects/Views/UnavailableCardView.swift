import SwiftUI

/// What the editor files declare that Cleat cannot run, and why (ADR-0005).
struct UnavailableCardView: View {
    let configurations: [RunConfiguration]

    var body: some View {
        let unavailable = configurations.filter { $0.unavailableReason != nil }
        if !unavailable.isEmpty {
            ProjectCardView(title: "Not runnable") {
                ForEach(unavailable) { configuration in
                    HStack(alignment: .firstTextBaseline, spacing: Spacing.small) {
                        Image(systemName: "nosign").accessibilityHidden(true)
                        Text(configuration.name)
                        Text(configuration.unavailableReason ?? "").font(.caption)
                    }
                    .foregroundStyle(.secondary)
                }
            }
        }
    }
}
