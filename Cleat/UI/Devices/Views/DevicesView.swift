import SwiftUI

struct DevicesView: View {
    let model: DevicesViewModel
    @State private var selection: Device.ID?

    var body: some View {
        content
            .toolbar {
                if model.isRefreshing {
                    ProgressView().controlSize(.small)
                }
                Button("Refresh", systemImage: "arrow.clockwise") { Task { await model.refresh() } }
                    .disabled(model.isRefreshing)
                    .help("Refresh Devices")
            }
            .task { await model.refresh() }
    }

    @ViewBuilder
    private var content: some View {
        if model.isEmpty && model.failures.isEmpty {
            if model.isRefreshing {
                DeviceListSkeletonView()
            } else {
                ContentUnavailableView(
                    "No Devices",
                    systemImage: "iphone.slash",
                    description: Text("Create a Simulator or Emulator, or connect a phone, then refresh.")
                )
            }
        } else {
            list
        }
    }

    private var list: some View {
        List(selection: $selection) {
            ForEach(model.groups) { group in
                Section(group.title) {
                    ForEach(group.devices) { device in
                        DeviceRowView(device: device)
                            .tag(device.id)
                            .contextMenu {
                                Button("Copy ID") { ClipboardService.copy(device.copyableID) }
                                Button("Copy Name") { ClipboardService.copy(device.name) }
                            }
                    }
                }
            }
            if !model.failures.isEmpty {
                Section("Not listed") {
                    ForEach(model.failures, id: \.self) { failure in
                        Label(failure, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                }
            }
        }
    }
}
