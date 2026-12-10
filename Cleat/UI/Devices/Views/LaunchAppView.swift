import SwiftUI

struct LaunchAppView: View {
    @State var model: LaunchAppViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: Spacing.small) {
            TextField("Filter", text: $model.filter, prompt: Text("Filter apps"))
                .textFieldStyle(.roundedBorder)
            apps.frame(maxWidth: .infinity, maxHeight: .infinity)
            if let error = model.launch?.error { ToolErrorText(error: error) }
        }
        .padding(Spacing.medium)
        .navigationTitle("Launch App on \(model.device.name)")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Launch") { Task { await model.run() } }
                    .disabled(model.selectedID == nil || model.launch?.isRunning == true)
            }
        }
        .task { await model.load() }
    }

    @ViewBuilder
    private var apps: some View {
        if let error = model.apps.error {
            ToolErrorText(error: error)
        } else if model.apps.isRunning {
            AppListSkeletonView()
        } else if model.shown.isEmpty {
            Text("No installed apps found.").foregroundStyle(.secondary)
        } else {
            List(model.shown, selection: $model.selectedID) { app in
                VStack(alignment: .leading, spacing: 0) {
                    Text(app.name)
                    if app.name != app.id {
                        Text(app.id).font(.caption).monospaced().foregroundStyle(.secondary)
                    }
                }
                .tag(app.id)
            }
        }
    }
}
