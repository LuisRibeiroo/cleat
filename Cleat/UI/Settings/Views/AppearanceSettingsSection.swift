import SwiftUI

struct AppearanceSettingsSection: View {
    @Bindable var model: PreferencesViewModel

    var body: some View {
        PaneSectionView(title: "Appearance") {
            PaneRowView(title: "Theme") {
                Picker("Theme", selection: $model.appearance) {
                    ForEach(AppearancePreference.allCases) { preference in
                        Label(preference.title, systemImage: preference.symbol).tag(preference)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .fixedSize()
            }
        }
    }
}
