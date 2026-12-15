import SwiftUI

/// The petrol header of the quick menu: what it acts on, and a dot for its state.
struct QuickMenuHeaderView: View {
    let title: String
    let subtitle: String
    var icon: NSImage?
    var dot: Color?

    var body: some View {
        HStack(spacing: Spacing.medium - 2) {
            QuickMenuIconView(image: icon)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.headline).foregroundStyle(.white).lineLimit(1)
                Text(subtitle).font(.caption).foregroundStyle(Palette.onPetrolSecondary).lineLimit(1)
            }
            Spacer(minLength: Spacing.small)
            if let dot {
                Circle().fill(dot).frame(width: 10, height: 10).accessibilityHidden(true)
            }
        }
        .padding(.horizontal, Spacing.medium + Spacing.tiny)
        .padding(.vertical, Spacing.medium + 2)
        .background(Palette.petrol)
    }
}
