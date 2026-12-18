import SwiftUI

/// One Device with logs: what it is, what was read on it and how that is going.
struct LogDeviceCardView: View {
    let title: String
    let device: Device?
    let stream: LogStream
    let run: Run?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.small) {
                tile
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).fontWeight(.semibold).lineLimit(1)
                    Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    state.font(.caption).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(Spacing.small + 2)
            .nauticalChoice(isSelected: isSelected, in: RoundedRectangle(cornerRadius: Radius.card))
        }
        .buttonStyle(.hoverPlain(in: RoundedRectangle(cornerRadius: Radius.card)))
        .help(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var tile: some View {
        if let device {
            PlatformTileView(platform: device.platform)
        } else {
            Image(systemName: "terminal")
                .foregroundStyle(.secondary)
                .frame(width: LayoutSize.deviceTile, height: LayoutSize.deviceTile)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: Radius.control))
                .accessibilityHidden(true)
        }
    }

    private var subtitle: String {
        let kind = device.map { $0.connection?.title ?? $0.kind.title }
        return [kind, stream.name].compactMap { $0 }.joined(separator: " · ")
    }

    @ViewBuilder
    private var state: some View {
        if let run {
            TimelineView(.periodic(from: run.startedAt, by: 1)) { context in
                let uptime = run.state.isActive ? run.startedAt.elapsedText(now: context.date) : nil
                label([run.state.title, uptime].compactMap { $0 }.joined(separator: " · "),
                      symbol: run.state.symbol, color: run.state.style)
            }
        } else if stream.isStopped {
            label("Stopped", symbol: "stop.circle", color: StateStyle.inactive)
        } else {
            label("Live", symbol: "circle.fill", color: StateStyle.active)
        }
    }

    private func label(_ text: String, symbol: String, color: Color) -> some View {
        Label {
            Text(text).monospacedDigit()
        } icon: {
            Image(systemName: symbol)
        }
        .foregroundStyle(color)
    }
}
