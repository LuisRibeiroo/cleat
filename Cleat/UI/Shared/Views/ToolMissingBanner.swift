import SwiftUI

/// Non-blocking notice that a saved Tool Path stopped existing (US-003).
struct ToolMissingBanner: View {
    let alerts: ToolAlerts

    var body: some View {
        if !alerts.missing.isEmpty {
            HStack {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(StateStyle.pending)
                    .accessibilityHidden(true)
                Text("Not found at the saved Tool Path: \(alerts.missing.map(\.title).joined(separator: ", ")).")
                Spacer()
                ToolSettingsButtonView()
                Button("Dismiss", systemImage: "xmark") { alerts.dismissAll() }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Dismiss")
            }
            .padding(Spacing.small)
            .background(.bar)
        }
    }
}
