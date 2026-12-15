import SwiftUI

/// The body of a sheet or pane: sections on the sand, scrolling when they do not fit.
struct PaneScrollView<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.large) {
                content
            }
            .padding(Spacing.large)
        }
        .nauticalSurface()
    }
}
