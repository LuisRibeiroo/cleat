import SwiftUI

/// The title of a pane: the app icon, a heading and one line of help.
struct PaneHeaderView: View {
    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey?
    var iconSize = LayoutSize.paneIcon

    var body: some View {
        HStack(spacing: Spacing.medium + 2) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: iconSize, height: iconSize)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.title2.weight(.bold))
                if let subtitle {
                    Text(subtitle).font(.callout).foregroundStyle(.secondary)
                }
            }
        }
    }
}
