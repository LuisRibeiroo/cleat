import SwiftUI

struct AppLogsView: View {
    @State var model: AppLogsViewModel
    /// Called once the Log Stream is open.
    let opened: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            List(selection: $model.selected) {
                if !model.projectApps.isEmpty { projects }
                installed
            }
            if model.relaunches {
                Text("An iPhone app that is already running cannot be attached to. Cleat relaunches it with its console, which shows only what it prints.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(Spacing.medium)
        .navigationTitle("App Logs on \(model.device.name)")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button(model.relaunches ? "Relaunch with Console" : "Show Logs") {
                    if model.show() { opened() }
                }
                .disabled(model.selected == nil)
            }
        }
        .task { await model.load() }
    }

    private var projects: some View {
        Section("Projects") {
            ForEach(model.projectApps) { app in
                VStack(alignment: .leading, spacing: 0) {
                    Text(app.name)
                    Text(app.detail).font(.caption).monospaced().foregroundStyle(.secondary)
                }
                .tag(app.source)
            }
        }
    }

    private var installed: some View {
        Section("Installed apps") {
            if let error = model.apps.error {
                ToolErrorText(error: error)
            } else if model.apps.isRunning {
                Text("com.example.application").redacted(reason: .placeholder)
                    .accessibilityLabel("Reading apps")
            } else if model.installed.isEmpty {
                Text("No installed apps found.").foregroundStyle(.secondary)
            } else {
                ForEach(model.installed) { app in
                    VStack(alignment: .leading, spacing: 0) {
                        Text(app.name)
                        if app.name != app.id {
                            Text(app.id).font(.caption).monospaced().foregroundStyle(.secondary)
                        }
                    }
                    .tag(DeviceLogSource.app(id: app.id, name: app.name))
                }
            }
        }
    }
}
