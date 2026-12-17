import SwiftUI

/// A group of the Project screen: a small title over its content, on a paper card.
struct ProjectCardView<Content: View>: View {
    var title: LocalizedStringKey?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            if let title {
                Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            content
        }
        .padding(Spacing.medium + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .nauticalCard()
    }
}
