import SwiftUI

struct CommandLineSettingsSection: View {
    let model: CommandLineViewModel

    var body: some View {
        PaneSectionView(title: "Command line") {
            PaneRowView(title: model.status.link == .installed ? "Installed" : "Not installed") {
                Button(model.status.buttonTitle) { Task { await model.install() } }
                    .disabled(!model.status.canInstall)
            }
            VStack(alignment: .leading, spacing: Spacing.small) {
                Text(model.status.summary)
                if let advice = model.status.pathAdvice {
                    Text(advice).font(.caption.monospaced())
                }
                if let error = model.error {
                    Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(Palette.bad)
                }
                Text("Full path: \(model.status.helperPath)")
                Text("`cleat` lets an agent in a terminal run an app on a Device and read its logs, through this app. Runs stop when Cleat quits.")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task { await model.refresh() }
    }
}
