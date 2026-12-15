import SwiftUI

struct NewEmulatorView: View {
    @Bindable var model: CreateEmulatorViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        PaneScrollView {
            if model.needsJDK {
                PaneSectionView(title: "JDK needed") {
                    Text("`avdmanager` needs a JDK. Set the JDK Tool Path first.")
                    Button("Open Settings") { openSettings() }
                }
            } else {
                fields
            }
        }
        .navigationTitle("New Emulator")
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

    @ViewBuilder
    private var fields: some View {
        PaneSectionView(title: "Emulator") {
            PaneRowView(title: "Name") { TextField("Name", text: $model.name).textFieldStyle(.roundedBorder).paneControl() }
            PaneRowView(title: "Device profile") {
                Picker("Device profile", selection: $model.profile) {
                    ForEach(model.profiles, id: \.self) { Text($0).tag($0) }
                }
                .paneControl()
            }
            PaneRowView(title: "System image") {
                Picker("System image", selection: $model.imageID) {
                    ForEach(model.images) { Text($0.title).tag($0.id) }
                }
                .paneControl()
            }
        }
        if !model.name.isEmpty && !model.isNameValid {
            Text("Use only letters, digits, “.”, “_” and “-”.").font(.caption).foregroundStyle(StateStyle.failed)
        }
        if model.isLoading {
            ProgressView().controlSize(.small)
        }
        if let error = model.createError ?? model.loadError {
            Label(error, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(StateStyle.failed)
                .textSelection(.enabled)
        }
    }
}
