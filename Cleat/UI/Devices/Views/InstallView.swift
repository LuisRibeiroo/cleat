import SwiftUI

struct InstallView: View {
    @State var model: InstallViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        PaneScrollView {
            PaneSectionView(title: "App") {
                PaneRowView(title: "File") { Text(model.artifact.name).foregroundStyle(.secondary).lineLimit(1) }
                devices
            }
            if let reason = model.unavailableReason {
                Label(reason, systemImage: "exclamationmark.triangle")
                Button("Open Settings…") { openSettings() }
            }
            status
        }
        .navigationTitle("Install App")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Install") { Task { await model.run() } }
                    .disabled(!model.canInstall)
            }
        }
        .task { await model.load() }
    }

    @ViewBuilder
    private var devices: some View {
        if !model.devices.isEmpty {
            PaneRowView(title: "Device") {
                Picker("Device", selection: $model.selectedID) {
                    ForEach(model.devices) { device in
                        Text(device.name).tag(Device.ID?.some(device.id))
                    }
                }
                .paneControl()
            }
        } else if model.isLoadingDevices {
            PaneRowView(title: "Device") { Text("Looking for Devices") }
                .redacted(reason: .placeholder)
        } else {
            Text("No compatible Device is ready.").foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var status: some View {
        if model.install?.isRunning == true {
            ProgressView("Installing…")
        } else if let error = model.install?.error {
            ToolErrorText(error: error)
        } else if model.install?.value != nil {
            Label("Installed.", systemImage: "checkmark.circle.fill").foregroundStyle(StateStyle.active)
            if model.appID != nil {
                Button("Launch") { Task { await model.launchInstalled() } }
                    .disabled(model.launch?.isRunning == true)
            } else {
                Text("Launch it from the Device's menu.").foregroundStyle(.secondary)
            }
            if let error = model.launch?.error { ToolErrorText(error: error) }
        }
    }
}
