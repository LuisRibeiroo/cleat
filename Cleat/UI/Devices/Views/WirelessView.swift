import SwiftUI

struct WirelessView: View {
    @State var model: WirelessViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            discovered
            pairing
            Section("Connect by address") {
                HStack {
                    TextField("ip:port", text: $model.manualAddress)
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
        .formStyle(.grouped)
        .navigationTitle("Connect over Wi-Fi")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
        }
        .task { await model.watch() }
    }

    private var discovered: some View {
        Section("Phones with Wireless debugging") {
            if let error = model.discoveryError {
                Text(error).foregroundStyle(.secondary).textSelection(.enabled)
            } else if model.services.isEmpty {
                Text("None found yet. Turn on Wireless debugging on the phone, on this network.")
                    .foregroundStyle(.secondary)
            }
            ForEach(model.services) { service in
                LabeledContent {
                    if service.isPairing {
                        Button("Use to Pair") { model.pairingAddress = service.address }
                    } else {
                        Button("Connect") { Task { await model.connect(service.address) } }
                            .disabled(model.isBusy)
                    }
                } label: {
                    Text(service.name)
                    Text("\(service.isPairing ? "Pairing" : "Connect") · \(service.address)")
                }
            }
        }
    }

    private var pairing: some View {
        Section {
            TextField("Pairing ip:port", text: $model.pairingAddress)
            TextField("6-digit code", text: $model.pairingCode)
            Button("Pair") { Task { await model.pair() } }
                .disabled(!model.canPair)
        } header: {
            Text("Pair a new phone")
        } footer: {
            Text("On the phone, “Pair device with pairing code” shows the pairing port. It differs from the connect port on the Wireless debugging screen.")
        }
    }
}
