import SwiftUI

/// A Device of the popover: its platform, kind and state, and Shut Down or Boot. The whole row
/// takes the color of a Device that is up or on its way. Clicking it boots a Virtual Device
/// that is down and shows the window of one that is up; a Device with no button opens in Cleat.
struct MenuDeviceRowView: View {
    let device: Device
    let model: MenuViewModel
    let openCleat: () -> Void
    /// From the popover's edge, or from the card the row is in.
    var inset: CGFloat = Spacing.small

    var body: some View {
        let status = device.menuStatus(progress: model.progress(for: device))
        HStack(spacing: Spacing.medium - 2) {
            PlatformTileView(platform: device.platform, size: LayoutSize.menuDeviceTile)
            VStack(alignment: .leading, spacing: Spacing.tiny) {
                HStack(spacing: Spacing.small - 2) {
                    Text(device.name).fontWeight(.semibold).lineLimit(1)
                    DeviceKindChipView(device: device, isCompact: true)
                }
                statusLine(status)
            }
            Spacer(minLength: Spacing.small)
            action
        }
        .padding(.horizontal, Spacing.small)
        .padding(.vertical, Spacing.small - 1)
        .hoverHighlight(radius: Radius.control + 2)
        .background(
            status.tone == .inactive ? .clear : status.tone.fill.opacity(Tint.row),
            in: RoundedRectangle(cornerRadius: Radius.control + 2))
        .animation(Motion.state, value: status.tone)
        .onRowTap(perform: tapRow)
        .padding(.horizontal, inset)
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .accessibilityAction(.default, tapRow)
    }

    private var isBusy: Bool { model.progress(for: device) != nil }

    private func tapRow() {
        guard !isBusy else { return }
        switch device.menuRowTap {
        case .boot:
            perform(.boot)
        case .showWindow:
            Task {
                if await model.show(device) { PopoverWindow.dismiss() }
            }
        case .openCleat:
            model.showDevices()
            openCleat()
        }
    }

    private func perform(_ action: DeviceAction) {
        Task { await model.perform(action, on: device) }
    }

    private func statusLine(_ status: (title: String, tone: StatusTone)) -> some View {
        HStack(spacing: Spacing.tiny + 1) {
            StatusDotView(tone: status.tone, size: LayoutSize.menuStateDot)
            Text(status.title).font(.callout.weight(.bold)).foregroundStyle(status.tone.text)
                .contentTransition(.opacity)
            if let version = device.osVersion {
                Text("· \(version)").font(.caption).foregroundStyle(.secondary)
            }
        }
        .lineLimit(1)
    }

    @ViewBuilder
    private var action: some View {
        if let action = device.menuAction {
            let isBoot = action == .boot
            Button(isBoot ? "Boot" : "Shut Down", systemImage: isBoot ? "power" : "stop.fill") { perform(action) }
                .buttonStyle(.hoverBordered).controlSize(.small).disabled(isBusy)
        }
    }
}
