import SwiftUI

struct GeneralSettingsView: View {
    @Bindable var model: PreferencesViewModel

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
            PaneSectionView(title: "Startup") {
                PaneRowView(title: "Open at login") {
                    Toggle("Open at login", isOn: $model.opensAtLogin)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
                HStack(spacing: Spacing.small) {
                    Text(startupNote).font(.caption).foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                    if model.loginItem == .needsApproval {
                        Button("Open Login Items…", action: model.openLoginItems)
                    }
                }
            }
            SettingsProblemView(message: model.saveError ?? model.loginItemError)
        }
        // The user may have changed it in System Settings meanwhile.
        .onAppear(perform: model.refreshLoginItem)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.refreshLoginItem()
        }
    }

    private var startupNote: String {
        model.loginItem == .needsApproval
            ? "Allow Cleat in System Settings for it to open at login."
            : "Cleat starts in the menu bar when you sign in to this Mac."
    }
}
