import SwiftUI

/// Hot Reload, Hot Restart, Restart and Stop of a Run, or Run Again once it ended. The caller
/// styles the buttons.
struct RunActionsView: View {
    let run: Run
    let model: RunsViewModel
    /// Draws Hot Reload as the main action, where the buttons have a bezel.
    var highlightsReload = false

    var body: some View {
        HStack(spacing: Spacing.small) {
            if run.isReloading {
                ProgressView().controlSize(.small).transition(.opacity)
            } else if run.canReload {
                if highlightsReload {
                    hotReload.buttonStyle(.hoverProminent)
                } else {
                    hotReload
                }
                Button("Hot Restart", systemImage: RunSymbol.hotRestart) { Task { await run.reload(fullRestart: true) } }
                    .help("Hot restart")
            }
            if run.state.isActive {
                Button("Restart", systemImage: RunSymbol.restart) { Task { await model.restart(run) } }
                    .help("Stop this Run and start it again")
                Button("Stop", systemImage: RunSymbol.stop) { Task { await model.stop(run) } }
                    .help("Stop this Run")
            } else {
                Button("Run Again", systemImage: RunSymbol.run) { Task { await model.restart(run) } }
                    .help("Run again")
            }
        }
        .motion(Motion.list, value: run.isReloading)
        .animation(Motion.state, value: run.state.isActive)
    }

    private var hotReload: some View {
        Button("Hot Reload", systemImage: RunSymbol.hotReload) { Task { await run.reload(fullRestart: false) } }
            .help("Hot reload")
            .feedbackBounce(on: run.reloadMessage)
    }
}
