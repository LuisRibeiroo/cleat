import SwiftUI

struct UpdateSettingsSection: View {
    @Bindable var preferences: PreferencesViewModel
    let updates: UpdatesViewModel

    var body: some View {
        PaneSectionView(title: "Updates") {
            PaneRowView(title: "Check for updates automatically") {
                Toggle("Check for updates automatically", isOn: $preferences.autoUpdate)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
            PaneRowView(title: "Cleat") {
                HStack(spacing: Spacing.small) {
                    if updates.isBusy { ProgressView().controlSize(.small) }
                    if let update = updates.available {
                        Button(updates.source == .direct ? "Install \(update.version.description)…" : "Update \(update.version.description)…") {
                            Task { await updates.offerInstall() }
                        }
                        .disabled(updates.isBusy)
                    } else {
                        Button("Check Now") { Task { await updates.checkNow() } }
                            .disabled(updates.isBusy)
                    }
                }
            }
            VStack(alignment: .leading, spacing: Spacing.small) {
                Text(updates.status)
                Text(note)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var note: String {
        let asks = preferences.autoUpdate
            ? "Cleat checks on launch and once a day, and asks before it installs."
            : "Cleat does not check by itself; use Check Now."
        let stops = updates.source == .direct
            ? "Installing quits Cleat, which stops its Runs."
            : "This copy was installed by Homebrew: update it with \(InstallSource.homebrewCommand)."
        return "\(asks) \(stops)"
    }
}
