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
                        .buttonStyle(.borderedProminent)
                    Button("Hot Restart", systemImage: RunSymbol.hotRestart) { Task { await model.reload(run, fullRestart: true) } }
                        .buttonStyle(.bordered)
                }
                Spacer(minLength: 0)
                Button("Stop", systemImage: RunSymbol.stop) { Task { await model.stop(run) } }
                    .buttonStyle(.bordered)
                    .tint(StateStyle.failed)
            }
            .controlSize(.regular)
            .disabled(run.isReloading)
            if let message = run.reloadMessage {
                Text(message).font(.caption.weight(.medium)).foregroundStyle(StateStyle.active)
            }
            QuickMenuLogView(model: model)
            if model.activeRuns.count > 1 {
                QuickMenuRowView(
                    title: "Switch Run", detail: "\(model.activeRuns.count) active", systemImage: "arrow.left.arrow.right",
                    action: model.nextRun)
            }
        }
    }
}
