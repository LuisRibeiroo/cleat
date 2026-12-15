import SwiftUI

struct DeepLinkView: View {
    @State var model: DeepLinkViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        PaneScrollView {
            PaneSectionView(title: "Link") {
                PaneRowView(title: "URL") {
                    TextField("URL", text: $model.url, prompt: Text("myapp://path")).textFieldStyle(.roundedBorder).paneControl()
                }
                PaneRowView(title: "Device") {
                    Picker("Device", selection: $model.selectedID) {
                        ForEach(model.devices) { device in
                            Text(device.name).tag(Device.ID?.some(device.id))
                        }
                    }
                    .paneControl()
                }
            }
            if let error = model.open?.error {
                ToolErrorText(error: error)
            } else if model.open?.value != nil {
                Label("Opened.", systemImage: "checkmark.circle.fill").foregroundStyle(StateStyle.active)
            }
            if !model.history.isEmpty {
                PaneSectionView(title: "Recent") {
                    ForEach(model.history, id: \.self) { url in
                        Button(url) { model.url = url }.buttonStyle(.link)
                    }
                }
            }
        }
        .navigationTitle(model.project.map { "Deep Link · \($0.name)" } ?? "Deep Link")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Open") { Task { await model.run() } }
                    .disabled(!model.isValid || model.selectedID == nil || model.open?.isRunning == true)
            }
        }
        .task { await model.load() }
    }
}
