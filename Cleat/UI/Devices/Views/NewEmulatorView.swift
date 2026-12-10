import SwiftUI

struct NewEmulatorView: View {
    @Bindable var model: CreateEmulatorViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Form {
            if model.needsJDK {
                Text("`avdmanager` needs a JDK. Set the JDK Tool Path first.")
                Button("Open Settings") { openSettings() }
            } else {
                fields
            }
        }
        .formStyle(.grouped)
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
        TextField("Name", text: $model.name)
        if !model.name.isEmpty && !model.isNameValid {
            Text("Use only letters, digits, “.”, “_” and “-”.").font(.caption).foregroundStyle(StateStyle.failed)
        }
        if model.isLoading {
            ProgressView().controlSize(.small)
        }
        Picker("Device profile", selection: $model.profile) {
            ForEach(model.profiles, id: \.self) { Text($0).tag($0) }
        }
        Picker("System image", selection: $model.imageID) {
            ForEach(model.images) { Text($0.title).tag($0.id) }
        }
        if let error = model.createError ?? model.loadError {
            Label(error, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(StateStyle.failed)
                .textSelection(.enabled)
        }
    }
}
