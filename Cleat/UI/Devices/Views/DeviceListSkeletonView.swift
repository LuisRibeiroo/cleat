import SwiftUI

/// The list's layout with placeholder rows, while there is no cached list.
struct DeviceListSkeletonView: View {
    private let placeholder = Device(
        id: "placeholder", name: "Placeholder Device", platform: .ios, kind: .simulator,
        state: .shutdown, osVersion: "iOS 00.0")

    var body: some View {
        List {
            Section("Loading Devices") {
                ForEach(0..<4, id: \.self) { _ in
                    DeviceRowView(device: placeholder)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .redacted(reason: .placeholder)
        .accessibilityLabel("Loading Devices")
    }
}
