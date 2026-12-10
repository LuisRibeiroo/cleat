import SwiftUI

struct DeviceRowView: View {
    let device: Device
    var actions: DeviceActionsViewModel?
    var tools: DeviceToolsViewModel?

    var body: some View {
        HStack(spacing: Spacing.small) {
            Image(systemName: device.state.symbol)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            summary
            Spacer()
            controls
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(device.name)
            Text(details).font(.caption).foregroundStyle(.secondary)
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

    private var details: String {
        [device.osVersion, device.kind.title, device.connection?.title, device.state.title]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    private var tint: Color {
        switch device.state {
        case .booted, .connected: StateStyle.active
        case .booting, .shuttingDown, .unauthorized: StateStyle.pending
        case .shutdown, .offline, .unavailable: StateStyle.inactive
        }
    }
}
