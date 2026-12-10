import SwiftUI

struct SettingsView: View {
    let model: ToolPathsViewModel

    var body: some View {
        Form {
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
