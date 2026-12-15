import SwiftUI

/// The small caps title of a section of the popover, with an optional count.
struct MenuSectionLabelView: View {
    let title: String
    var trailing: String?

    var body: some View {
        HStack {
            Text(title).textCase(.uppercase)
            Spacer()
            if let trailing { Text(trailing) }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.tertiary)
        .padding(.horizontal, Spacing.medium + Spacing.tiny)
        .padding(.top, Spacing.medium)
        .padding(.bottom, Spacing.tiny)
    }
}
