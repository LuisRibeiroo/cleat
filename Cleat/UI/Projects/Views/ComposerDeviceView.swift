import SwiftUI

/// The Devices the composed Run can start on, and the Virtual Devices it could boot for it.
struct ComposerDeviceView: View {
    let project: Project
    let configuration: RunConfiguration
    let model: RunComposerViewModel

    private let columns = [GridItem(.adaptive(minimum: LayoutSize.deviceCardMinWidth), spacing: Spacing.small)]

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            if configuration.needsDevice {
                ready
                boot
            } else {
                Text("Its `launch.json` entry already names the Device.").foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var ready: some View {
        let devices = model.runs.readyDevices(for: configuration)
        let selected = model.device(for: configuration, of: project)
        if !devices.isEmpty {
            LazyVGrid(columns: columns, spacing: Spacing.small) {
                ForEach(devices) { device in
                    ComposerDeviceCardView(device: device, isSelected: device.id == selected?.id) {
                        model.selectDevice(device.id, in: project)
                    }
                }
            }
            if let selected, let warning = model.runs.replacementWarning(of: project, on: selected.id),
               model.runToRestart(configuration, of: project) == nil {
                Label(warning, systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.secondary)
            }
        } else if model.runs.isRefreshingDevices {
            HStack {
                ProgressView().controlSize(.small)
                Text("Looking for Devices…").foregroundStyle(.secondary)
            }
        } else {
            Text("No compatible Device is ready. Boot a Virtual Device or connect a Physical Device.")
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var boot: some View {
        let bootable = model.runs.bootableDevices(for: configuration)
        if !bootable.isEmpty {
            Menu("Boot a Virtual Device", systemImage: "power") {
                ForEach(bootable) { device in
                    Button("\(device.name) \(device.osVersion ?? "")") { Task { await model.boot(device) } }
                }
            }
            .fixedSize()
        }
        ForEach(model.bootStatus(for: configuration), id: \.name) { status in
            if let progress = status.progress {
                HStack {
                    ProgressView().controlSize(.small)
                    Text("\(status.name): \(progress)").font(.caption).foregroundStyle(.secondary)
                }
            } else if let error = status.error {
                Label("\(status.name): \(error)", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).foregroundStyle(StateStyle.failed).textSelection(.enabled)
            }
        }
    }
}
