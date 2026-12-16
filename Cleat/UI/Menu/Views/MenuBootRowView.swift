import SwiftUI

/// Opens and closes the list of Virtual Devices to boot. The whole row is the button.
struct MenuBootRowView: View {
    let count: Int
    let isExpanded: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: Spacing.small) {
                Label("Boot", systemImage: "power").fontWeight(.semibold)
                Spacer()
                Text("\(count) available").font(.caption).foregroundStyle(.tertiary)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Spacing.small)
            .padding(.vertical, Spacing.small + 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverHighlight()
        .padding(.horizontal, Spacing.small)
        .padding(.vertical, Spacing.tiny - 1)
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
    }
}
