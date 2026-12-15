import SwiftUI

/// One setting of a `PaneSectionView`: its name on the left, its control on the right.
struct PaneRowView<Control: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: Spacing.medium) {
            Text(title)
            Spacer(minLength: Spacing.medium)
            control
        }
    }
}
