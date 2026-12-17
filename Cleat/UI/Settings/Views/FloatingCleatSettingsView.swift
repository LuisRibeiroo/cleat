import SwiftUI

struct FloatingCleatSettingsView: View {
    @Bindable var model: PreferencesViewModel

    var body: some View {
        PaneScrollView {
            CleatScreenPreviewView(visibility: model.quickAccess, size: model.quickAccessSize)
            HStack(spacing: Spacing.small) {
                ForEach(QuickAccessVisibility.allCases) { visibility in
                    ChoiceCardView(
                        title: visibility.title, note: visibility.note,
                        isSelected: model.quickAccess == visibility
                    ) { model.quickAccess = visibility }
                }
            }
            // Every card as tall as the one with the most text.
            .frame(minHeight: LayoutSize.choiceCardHeight)
            .fixedSize(horizontal: false, vertical: true)
            PaneSectionView(title: "Size") {
                PaneRowView(title: "Size") {
                    Picker("Size", selection: $model.quickAccessSize) {
                        ForEach(HandleSize.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .paneControl()
                }
                Text("A Cleat held on the edge of the screen you are working on, with quick actions for the running app. Drag it to move it along an edge, or to another one.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            SettingsProblemView(message: model.saveError)
        }
    }
}

private extension QuickAccessVisibility {
    var note: String {
        switch self {
        case .whileRunning: "Appears with a Run and leaves with it."
        case .always: "Stays on the edge of the screen."
        case .off: "Only the menu bar icon."
        }
    }
}
