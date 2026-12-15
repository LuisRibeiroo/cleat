import SwiftUI

/// An active Run: where it runs, its uptime and every action one click away.
struct MenuRunCardView: View {
    let run: Run
    let model: MenuViewModel
    let openWindow: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small + Spacing.tiny / 2) {
            HStack(spacing: Spacing.small) {
                Image(systemName: run.state.symbol).foregroundStyle(run.state.style).accessibilityHidden(true)
                Text(run.title).fontWeight(.semibold).lineLimit(1)
                Spacer()
                uptime
            }
            if let device = run.device {
                HStack(spacing: Spacing.small - 2) {
                    PlatformTileView(platform: device.platform, size: 16)
                    Text("\(device.name) · \(run.state.title)").font(.caption).foregroundStyle(.secondary)
                }
            } else {
                Text(run.state.title).font(.caption).foregroundStyle(.secondary)
            }
            actions
        }
        .padding(Spacing.medium)
        .nauticalCard()
        .padding(.horizontal, Spacing.medium)
    }

    private var uptime: some View {
        TimelineView(.periodic(from: run.startedAt, by: 1)) { context in
            let seconds = max(context.date.timeIntervalSince(run.startedAt), 0)
            Text(Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond)))
                .font(.caption.monospacedDigit()).foregroundStyle(StateStyle.active)
        }
    }

    private var actions: some View {
        HStack(spacing: Spacing.small - 2) {
            if run.canReload {
                Button("Hot Reload", systemImage: "bolt.fill") { Task { await run.reload(fullRestart: false) } }
                    .buttonStyle(.borderedProminent)
                    .disabled(run.isReloading)
                Button("Hot Restart", systemImage: "bolt.circle") { Task { await run.reload(fullRestart: true) } }
                    .disabled(run.isReloading)
            }
            Button("Show Log", systemImage: "text.alignleft") {
                model.showLog(of: run)
                openWindow()
            }
            .labelStyle(.iconOnly)
            .help("Show Log")
            Spacer()
            Button("Stop", systemImage: "stop.fill") { Task { await model.sources.runsModel.stop(run) } }
                .tint(StateStyle.failed)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }
}
