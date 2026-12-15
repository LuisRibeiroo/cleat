import SwiftUI

struct DeviceRowView: View {
    let device: Device
    var actions: DeviceActionsViewModel?
    var tools: DeviceToolsViewModel?

    var body: some View {
        HStack(spacing: Spacing.medium) {
            PlatformTileView(platform: device.platform)
            summary
            Spacer(minLength: Spacing.small)
            DeviceStateView(state: device.state)
            controls
        }
        .padding(.vertical, Spacing.tiny)
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: Spacing.small) {
                Text(device.name).fontWeight(.semibold).lineLimit(1)
                DeviceKindChipView(device: device)
            }
            if let version = device.osVersion {
                Text(version).font(.caption).foregroundStyle(.secondary)
            }
            if let hint = device.state.hint {
                Text(hint).font(.caption).foregroundStyle(.secondary)
            }
            if let error = actions?.error(for: device.id) {
                errorLine(error)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func errorLine(_ error: String) -> some View {
        HStack(alignment: .top, spacing: Spacing.tiny) {
            Image(systemName: "xmark.octagon.fill").foregroundStyle(StateStyle.failed)
                .accessibilityLabel("Failed")
            Text(error).textSelection(.enabled)
            Button("Dismiss") { actions?.dismissError(for: device.id) }
                .buttonStyle(.link)
        }
        .font(.caption)
    }

    @ViewBuilder
    private var controls: some View {
        if let actions, let tools {
            if let recording = tools.recording(on: device.id) {
                RecordingControlView(recording: recording, model: tools)
            }
            if let progress = actions.progress(for: device.id) {
                ProgressView().controlSize(.small)
                Text(progress).font(.caption).foregroundStyle(.secondary)
            } else {
                if tools.isCapturing(device.id) { ProgressView().controlSize(.small) }
                DeviceActionButtons(device: device, actions: actions, tools: tools)
            }
        }
    }
}
