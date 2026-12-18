import SwiftUI

/// Picks the Device for a Run.
struct RunDeviceSheet: View {
    let choice: RunsViewModel.Choice
    @Bindable var model: RunsViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            Text("\(choice.configuration.startTitle) \(choice.configuration.name)").font(.headline)
            devices
            if let warning = model.replacementWarning {
                Label(warning, systemImage: "exclamationmark.triangle")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            buttons
        }
        .padding(Spacing.large)
        .frame(width: LayoutSize.sheetWidth, height: LayoutSize.sheetHeight)
    }

    @ViewBuilder
    private var devices: some View {
        if !model.compatibleDevices.isEmpty {
            List(model.compatibleDevices, selection: $model.selectedDeviceID) { device in
                Label(device.name, systemImage: device.kind == .physical ? "iphone" : "iphone.gen3.radiowaves.left.and.right")
                    .badge(device.osVersion ?? "")
                    .tag(device.id)
            }
        } else if model.isRefreshingDevices {
            HStack {
                ProgressView().controlSize(.small)
                Text("Looking for Devices…").foregroundStyle(.secondary)
            }
        } else {
            Text("No compatible Device is ready. Boot a Virtual Device or connect a Physical Device in Devices.")
                .foregroundStyle(.secondary)
        }
    }

    private var buttons: some View {
        HStack {
            Button("Cancel", role: .cancel) { model.choice = nil }
                .keyboardShortcut(.cancelAction)
            Spacer()
            if model.runOnSelectedDevice != nil {
                if !choice.configuration.attaches {
                    Button("Start New Run") { Task { await model.confirm(asNew: true) } }
                }
                Button(choice.configuration.restartTitle) { Task { await model.confirm(asNew: false) } }
                    .keyboardShortcut(.defaultAction)
            } else {
                Button(choice.configuration.startTitle) { Task { await model.confirm(asNew: true) } }
                    .keyboardShortcut(.defaultAction)
                    .disabled(model.compatibleDevices.isEmpty)
            }
        }
    }
}
