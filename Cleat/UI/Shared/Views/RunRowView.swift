import SwiftUI

/// One Run: what, where, state, uptime and its actions.
struct RunRowView: View {
    let run: Run
    let model: RunsViewModel
    var showsLogButton = false

    var body: some View {
        HStack(spacing: Spacing.small) {
            Image(systemName: run.state.symbol)
                .foregroundStyle(run.state.style)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(run.configuration.name).lineLimit(1)
                details.font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            actions.buttonStyle(.borderless).labelStyle(.iconOnly)
        }
    }

    private var details: some View {
        TimelineView(.periodic(from: run.startedAt, by: 1)) { context in
            let seconds = (run.endedAt ?? context.date).timeIntervalSince(run.startedAt)
            let uptime = Duration.seconds(max(seconds, 0)).formatted(.time(pattern: .hourMinuteSecond))
            let parts = [run.state.title, run.device?.name, uptime, run.reloadMessage]
            Text(parts.compactMap { $0 }.joined(separator: " · "))
        }
    }

    private var actions: some View {
        HStack(spacing: Spacing.small) {
            if run.isReloading {
                ProgressView().controlSize(.small)
            } else if run.canReload {
                Button("Hot Reload", systemImage: RunSymbol.hotReload) { Task { await run.reload(fullRestart: false) } }
                    .help("Hot reload")
                Button("Hot Restart", systemImage: RunSymbol.hotRestart) { Task { await run.reload(fullRestart: true) } }
                    .help("Hot restart")
            }
            if run.state.isActive {
                Button("Restart", systemImage: run.configuration.restartSymbol) { Task { await model.restart(run) } }
                    .help("Stop this Run and start it again")
                Button("Stop", systemImage: RunSymbol.stop) { Task { await model.stop(run) } }
                    .help("Stop this Run")
            } else {
                Button("Run Again", systemImage: RunSymbol.run) { Task { await model.restart(run) } }
                    .help("Run again")
            }
            if showsLogButton {
                Button("Show Log", systemImage: "text.alignleft") { model.showLog(of: run) }
                    .help("Show the Log Stream")
                if run.configuration.extraArgumentsTarget != nil {
                    ExtraArgumentsMenuView(project: run.project, configuration: run.configuration, runs: model)
                }
            }
        }
    }
}
