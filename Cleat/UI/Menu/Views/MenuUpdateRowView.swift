import SwiftUI

/// The popover row that shows a newer release and offers it.
struct MenuUpdateRowView: View {
    let update: AvailableUpdate
    let offer: () -> Void

    var body: some View {
        Button(action: offer) {
            Label("Update to \(update.version.description)…", systemImage: "arrow.down.circle.fill")
                .foregroundStyle(Palette.accent)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Spacing.small + 2)
                .padding(.vertical, Spacing.small - 1)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
