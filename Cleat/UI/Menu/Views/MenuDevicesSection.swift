import SwiftUI

/// Running Devices, and the Virtual Devices that can be booted.
struct MenuDevicesSection: View {
    let model: MenuViewModel
    @State private var isBootExpanded = false

    var body: some View {
        MenuSectionLabelView(title: "Devices", trailing: "\(model.runningDevices.count) running")
        if model.runningDevices.isEmpty {
            Text("No Device is running")
                .font(.callout).foregroundStyle(.secondary)
                .padding(.horizontal, Spacing.medium + Spacing.tiny)
                .padding(.vertical, Spacing.tiny)
        }
        ForEach(model.runningDevices) { device in
            MenuDeviceRowView(device: device, model: model)
        }
        if !model.bootableDevices.isEmpty {
            boot
        }
        ForEach(model.deviceErrors, id: \.device.id) { failure in
            Label("\(failure.device.name): \(failure.message)", systemImage: "xmark.octagon.fill")
                .font(.caption).foregroundStyle(StateStyle.failed)
                .padding(.horizontal, Spacing.medium + Spacing.tiny)
        }
    }

    private var boot: some View {
        DisclosureGroup(isExpanded: $isBootExpanded) {
            VStack(spacing: 0) {
                ForEach(model.bootableDevices) { device in
                    MenuDeviceRowView(device: device, model: model)
                }
            }
            .nauticalCard()
            .padding(.top, Spacing.small)
        } label: {
            HStack {
                Label("Boot", systemImage: "power").fontWeight(.semibold)
                Spacer()
                Text("\(model.bootableDevices.count) available").font(.caption).foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, Spacing.medium + Spacing.tiny)
        .padding(.vertical, Spacing.small)
    }
}
