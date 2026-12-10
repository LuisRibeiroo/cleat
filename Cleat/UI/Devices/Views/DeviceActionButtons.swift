import SwiftUI

/// The primary action of a row, and the rest in a menu.
struct DeviceActionButtons: View {
    let device: Device
    let actions: DeviceActionsViewModel

    var body: some View {
        let available = DeviceAction.available(for: device)
        if let primary = available.first {
            button(primary).controlSize(.small)
            Menu("More actions", systemImage: "ellipsis.circle") {
                ForEach(available.dropFirst(), id: \.self, content: button)
            }
            .labelStyle(.iconOnly)
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("More actions for \(device.name)")
        }
    }

    private func button(_ action: DeviceAction) -> some View {
        Button(action.title, role: action.needsConfirmation ? .destructive : nil) {
            Task { await actions.request(action, on: device) }
        }
    }
}
