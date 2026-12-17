import SwiftUI

struct GeneralSettingsView: View {
    let model: PreferencesViewModel

    var body: some View {
        PaneScrollView {
            PaneSectionView(title: "Appearance") {
                HStack(spacing: Spacing.large) {
                    ForEach(AppearancePreference.allCases) { preference in
                        ThemeCardView(preference: preference, isSelected: model.appearance == preference) {
                            model.appearance = preference
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }
            SettingsProblemView(message: model.saveError)
        }
    }
}
