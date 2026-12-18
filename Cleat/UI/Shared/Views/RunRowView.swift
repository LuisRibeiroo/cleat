import SwiftUI

/// One Run: what, where, state, uptime and its actions.
struct RunRowView: View {
    let run: Run
    let model: RunsViewModel
    var showsLogButton = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: Spacing.small) {
            Image(systemName: run.state.symbol)
                .foregroundStyle(run.state.style)
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.pulse, isActive: run.state == .starting && !reduceMotion)
                .animation(Motion.state, value: run.state)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(run.configuration.name).lineLimit(1)
                details.font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            actions.buttonStyle(.hoverBorderless).labelStyle(.iconOnly)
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
            RunActionsView(run: run, model: model)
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
