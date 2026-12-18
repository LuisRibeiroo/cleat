import SwiftUI

/// An active Run: where it runs, its uptime and every action one click away. The card itself
/// opens its log.
struct MenuRunCardView: View {
    let run: Run
    let model: MenuViewModel
    let openWindow: () -> Void

    var body: some View {
        MenuStateCardView(tone: run.state == .starting ? .pending : .active, title: run.state.title, action: tapCard) {
            uptime
        } content: {
            Text(run.title).fontWeight(.bold).lineLimit(1)
            if let device = run.device { MenuRunDeviceView(device: device) }
            actions
        }
    }

    /// A click on a disabled reload button falls through to the card, so it waits too.
    private func tapCard() {
        if !run.isReloading { showLog() }
    }

    private func showLog() {
        model.showLog(of: run)
        openWindow()
    }

    private var uptime: some View {
        TimelineView(.periodic(from: run.startedAt, by: 1)) { context in
            let seconds = max(context.date.timeIntervalSince(run.startedAt), 0)
            Text(Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond)))
        }
    }

    private var actions: some View {
        HStack(spacing: Spacing.small - 2) {
            if run.canReload {
                Button("Hot Reload", systemImage: RunSymbol.hotReload) { Task { await run.reload(fullRestart: false) } }
                    .buttonStyle(.hoverProminent)
                    .feedbackBounce(on: run.reloadMessage)
                    .disabled(run.isReloading)
                Button("Hot Restart", systemImage: RunSymbol.hotRestart) { Task { await run.reload(fullRestart: true) } }
                    .disabled(run.isReloading)
            }
            Button("Show Log", systemImage: "text.alignleft", action: showLog)
            .labelStyle(.iconOnly)
            .help("Show Log")
            Spacer()
            Button(run.stopTitle, systemImage: run.stopSymbol) { Task { await model.sources.runsModel.stop(run) } }
                .help(run.stopHelp)
                .tint(StateStyle.failed)
        }
        .buttonStyle(.hoverBordered)
        .controlSize(.small)
    }
}
