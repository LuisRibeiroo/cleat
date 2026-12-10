import SwiftUI

/// Running Devices, and the Virtual Devices that can be booted.
struct MenuDevicesSection: View {
    let model: MenuViewModel

    var body: some View {
        Section("Devices") {
            if model.runningDevices.isEmpty {
                Text("No Device is running")
            }
            ForEach(model.runningDevices) { device in
                if let progress = model.progress(for: device) {
                    Text("\(device.name) · \(progress)")
                } else if DeviceAction.available(for: device).contains(.shutDown) {
                    Button("Shut Down \(device.name)", systemImage: "stop.circle") {
                        Task { await model.perform(.shutDown, on: device) }
                    }
                } else {
                    // A Physical Device is not ours to shut down.
                    Text(device.name)
                }
            }
            if !model.bootableDevices.isEmpty {
                Menu("Boot") {
                    ForEach(model.bootableDevices) { device in
                        Button(model.progress(for: device).map { "\(device.name) · \($0)" } ?? device.name) {
                            Task { await model.perform(.boot, on: device) }
                        }
                        .disabled(model.progress(for: device) != nil)
                    }
                }
            }
            ForEach(model.deviceErrors, id: \.device.id) { failure in
                Text("\(failure.device.name): \(failure.message)")
            }
        }
    }
}
