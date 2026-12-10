import SwiftUI

/// The primary action of a row, and the rest in a menu.
struct DeviceActionButtons: View {
    let device: Device
    let actions: DeviceActionsViewModel
    let tools: DeviceToolsViewModel

    var body: some View {
        let lifecycle = DeviceAction.available(for: device)
        if let primary = lifecycle.first {
            button(primary).controlSize(.small)
        }
        if !lifecycle.isEmpty || device.isReady {
            Menu("More actions", systemImage: "ellipsis.circle") {
                if device.isReady {
                    readyActions
                    if !lifecycle.isEmpty { Divider() }
                }
                ForEach(lifecycle.dropFirst(), id: \.self, content: button)
            }
            .labelStyle(.iconOnly)
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("More actions for \(device.name)")
        }
    }

    @ViewBuilder
    private var readyActions: some View {
        Button("Take Screenshot") { Task { await tools.screenshot(device) } }
        Button(tools.recording(on: device.id) == nil ? "Record Screen" : "Stop Recording") {
            Task { await tools.toggleRecording(device) }
        }
        Button("Open Deep Link…") { tools.sheet = .deepLink(device, nil) }
        Button("Launch App…") { tools.sheet = .launch(device) }
        Divider()
        Button("Show App Logs…") { tools.sheet = .appLogs(device) }
        // Absent, not disabled, where a Device cannot give them (ADR-0002).
        if DeviceLogSource.wholeDevice.isAvailable(on: device) {
            Button("Show Device Logs") { tools.showDeviceLogs(device) }
        }
    }

    private func button(_ action: DeviceAction) -> some View {
        Button(action.title, role: action.needsConfirmation ? .destructive : nil) {
            Task { await actions.request(action, on: device) }
        }
    }
}
