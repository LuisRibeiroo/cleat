import SwiftUI

/// Starts the last Run again, on the Device it had.
struct MenuRunAgainRowView: View {
    let last: LastRunRepository.LastRun
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.medium - 2) {
                Image(systemName: "arrow.clockwise").foregroundStyle(Palette.accent).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Run \(last.title) Again").fontWeight(.semibold).lineLimit(1)
                    if let device = last.deviceName {
                        Text("on \(device)").font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Spacing.medium)
            .padding(.vertical, Spacing.small + 1)
            .contentShape(Rectangle())
            .hoverHighlight(radius: Radius.card)
        }
        .buttonStyle(.plain)
        .nauticalCard()
        .padding(.horizontal, Spacing.medium)
    }
}
