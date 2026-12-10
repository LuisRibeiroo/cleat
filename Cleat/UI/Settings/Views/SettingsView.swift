import SwiftUI

struct SettingsView: View {
    let model: ToolPathsViewModel
    let logs: LogSettingsViewModel

    var body: some View {
        Form {
            LogSettingsSection(model: logs)
            ToolPathsSection(model: model)
            Section {
                HStack {
                    Button("Detect again") { Task { await model.detectAgain() } }
                        .disabled(model.isDetecting)
                    if model.isDetecting { ProgressView().controlSize(.small) }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: LayoutSize.settingsWidth, height: LayoutSize.settingsHeight)
        .task { await model.load() }
    }
}
