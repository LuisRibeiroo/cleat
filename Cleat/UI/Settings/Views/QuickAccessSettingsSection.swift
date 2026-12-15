import SwiftUI

struct QuickAccessSettingsSection: View {
    @Bindable var model: PreferencesViewModel

    var body: some View {
        PaneSectionView(title: "Floating Cleat") {
            PaneRowView(title: "Show") {
                Picker("Show", selection: $model.quickAccess) {
                    ForEach(QuickAccessVisibility.allCases) { Text($0.title).tag($0) }
                }
                .paneControl()
            }
            PaneRowView(title: "Size") {
                Picker("Size", selection: $model.quickAccessSize) {
                    ForEach(HandleSize.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .paneControl()
            }
            Text("A Cleat held on the edge of the screen you are working on, with quick actions for the running app. Drag it to move it along an edge, or to another one.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}
