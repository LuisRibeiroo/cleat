import SwiftUI

struct WirelessView: View {
    @State var model: WirelessViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        PaneScrollView {
            discovered
            pairing
            PaneSectionView(title: "Connect by address") {
                HStack {
                    TextField("ip:port", text: $model.manualAddress).textFieldStyle(.roundedBorder)
                    Button("Connect") { Task { await model.connect(model.manualAddress) } }
                        .disabled(!model.canConnect)
                }
            }
            if let message = model.message {
                Label(message, systemImage: model.failed ? "xmark.octagon.fill" : "checkmark.circle.fill")
                    .foregroundStyle(model.failed ? StateStyle.failed : StateStyle.active)
                    .textSelection(.enabled)
            }
            Text("iPhones appear in Devices on their own once paired in Xcode or Finder. Cleat does not pair them.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .navigationTitle("Connect over Wi-Fi")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
        }
        .task { await model.watch() }
    }

    private var discovered: some View {
        PaneSectionView(title: "Phones with Wireless debugging") {
            if let error = model.discoveryError {
                Text(error).foregroundStyle(.secondary).textSelection(.enabled)
            } else if model.services.isEmpty {
                Text("None found yet. Turn on Wireless debugging on the phone, on this network.")
                    .foregroundStyle(.secondary)
            }
            ForEach(model.services) { service in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(service.name)
                        Text("\(service.isPairing ? "Pairing" : "Connect") · \(service.address)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if service.isPairing {
                        Button("Use to Pair") { model.pairingAddress = service.address }
                    } else {
                        Button("Connect") { Task { await model.connect(service.address) } }
                            .disabled(model.isBusy)
                    }
                }
            }
        }
    }

    private var pairing: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            PaneSectionView(title: "Pair a new phone") {
                PaneRowView(title: "Pairing ip:port") {
                    TextField("Pairing ip:port", text: $model.pairingAddress).textFieldStyle(.roundedBorder).paneControl()
                }
                PaneRowView(title: "6-digit code") {
                    TextField("6-digit code", text: $model.pairingCode).textFieldStyle(.roundedBorder).paneControl()
                }
                Button("Pair") { Task { await model.pair() } }
                    .disabled(!model.canPair)
            }
            Text("On the phone, “Pair device with pairing code” shows the pairing port. It differs from the connect port on the Wireless debugging screen.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}
