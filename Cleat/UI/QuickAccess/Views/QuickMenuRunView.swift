import SwiftUI

/// The actions of an active Run: reload and restart (when Flutter allows it), stop, its log.
struct QuickMenuRunView: View {
    let run: Run
    let model: QuickAccessViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            HStack(spacing: Spacing.small - 2) {
                if run.canReload {
                    Button("Hot Reload", systemImage: RunSymbol.hotReload) { Task { await model.reload(run, fullRestart: false) } }
                        .buttonStyle(.hoverProminent)
                        .feedbackBounce(on: run.reloadMessage)
                    Button("Hot Restart", systemImage: RunSymbol.hotRestart) { Task { await model.reload(run, fullRestart: true) } }
                        .buttonStyle(.hoverBordered)
                }
                Spacer(minLength: 0)
                Button(run.stopTitle, systemImage: run.stopSymbol) { Task { await model.stop(run) } }
                    .help(run.stopHelp)
                    .buttonStyle(.hoverBordered)
                    .tint(StateStyle.failed)
            }
            .controlSize(.regular)
            .disabled(run.isReloading)
            if let message = run.reloadMessage {
                Text(message).font(.caption.weight(.medium)).foregroundStyle(StateStyle.active)
                    .transition(.opacity)
            }
            QuickMenuLogView(model: model)
        }
        .motion(Motion.list, value: run.reloadMessage)
    }
}
