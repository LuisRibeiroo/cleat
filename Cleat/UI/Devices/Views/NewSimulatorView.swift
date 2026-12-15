import SwiftUI

struct NewSimulatorView: View {
    @Bindable var model: CreateSimulatorViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        PaneScrollView {
            PaneSectionView(title: "Simulator") {
                PaneRowView(title: "Name") { TextField("Name", text: $model.name).textFieldStyle(.roundedBorder).paneControl() }
                PaneRowView(title: "Runtime") {
                    Picker("Runtime", selection: $model.runtimeID) {
                        ForEach(model.runtimes) { runtime in
                            Text("\(runtime.name) (\(runtime.supportedDeviceTypes.count) device types)").tag(runtime.id)
                        }
                    }
                    .paneControl()
                }
                PaneRowView(title: "Device type") {
                    Picker("Device type", selection: $model.deviceTypeID) {
                        ForEach(model.deviceTypes) { Text($0.name).tag($0.id) }
                    }
                    .paneControl()
                }
            }
            if let error = model.createError ?? model.loadError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(StateStyle.failed)
                    .textSelection(.enabled)
            }
        }
        .navigationTitle("New Simulator")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                if model.isCreating {
                    ProgressView().controlSize(.small)
                } else {
                    Button("Create") { Task { if await model.create() { dismiss() } } }
                        .disabled(!model.canCreate)
                }
            }
        }
        .frame(width: LayoutSize.sheetWidth, height: LayoutSize.sheetHeight)
        .task { await model.load() }
    }
}
