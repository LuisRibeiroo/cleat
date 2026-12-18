import SwiftUI

/// Running Devices, and the Virtual Devices that can be booted.
struct MenuDevicesSection: View {
    let model: MenuViewModel
    let openCleat: () -> Void

    var body: some View {
        MenuSectionLabelView(title: "Devices", trailing: "\(model.runningDevices.count) running")
        if model.runningDevices.isEmpty {
            Text("No Device is running")
                .font(.callout).foregroundStyle(.secondary)
                .padding(.horizontal, Spacing.medium + Spacing.tiny)
                .padding(.vertical, Spacing.tiny)
        }
        ForEach(model.runningDevices) { device in
            MenuDeviceRowView(device: device, model: model, openCleat: openCleat)
                .transition(Motion.item)
        }
        if !model.bootableDevices.isEmpty {
            MenuBootSection(model: model, openCleat: openCleat)
        }
        ForEach(model.deviceErrors, id: \.device.id) { failure in
            Label("\(failure.device.name): \(failure.message)", systemImage: "xmark.octagon.fill")
                .font(.caption).foregroundStyle(StateStyle.failed)
                .padding(.horizontal, Spacing.medium + Spacing.tiny)
        }
    }
}
