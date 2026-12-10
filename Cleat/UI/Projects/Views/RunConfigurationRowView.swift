import SwiftUI

struct RunConfigurationRowView: View {
    let configuration: RunConfiguration

    var body: some View {
        HStack {
            Image(systemName: configuration.unavailableReason == nil ? "play.circle" : "nosign")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(configuration.name)
                    .foregroundStyle(configuration.unavailableReason == nil ? .primary : .secondary)
                if let reason = configuration.unavailableReason {
                    Text("Not runnable: \(reason)").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .accessibilityElement(children: .combine)
    }
}
