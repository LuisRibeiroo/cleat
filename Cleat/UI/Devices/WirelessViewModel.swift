import Observation

@MainActor
@Observable
final class WirelessViewModel {
    private static let refreshInterval: Duration = .seconds(3)

    var pairingAddress = ""
    var pairingCode = ""
    var manualAddress = ""
    private(set) var services: [AdbService] = []
    private(set) var discoveryError: String?
    /// The tool's own words about the last pair or connect.
    private(set) var message: String?
    private(set) var failed = false
    private(set) var isBusy = false

    private let service: WirelessService
    private let devices: DeviceRepository

    init(service: WirelessService, devices: DeviceRepository) {
        self.service = service
        self.devices = devices
    }

    var canPair: Bool {
        !isBusy && pairingAddress.contains(":") && pairingCode.trimmed.count == 6
    }

    var canConnect: Bool {
        !isBusy && manualAddress.contains(":")
    }

    /// Runs while the view is open.
    func watch() async {
        while !Task.isCancelled {
            await discover()
            try? await Task.sleep(for: Self.refreshInterval)
        }
    }

    func discover() async {
        switch await service.services() {
        case let .success(found):
            services = found
            discoveryError = nil
            if pairingAddress.isEmpty { pairingAddress = found.first(where: \.isPairing)?.address ?? "" }
        case let .failure(error):
            discoveryError = error.localizedDescription
        }
    }

    func pair() async {
        guard canPair else { return }
        await perform { [service, pairingAddress, pairingCode] in
            await service.pair(address: pairingAddress.trimmed, code: pairingCode.trimmed)
        }
    }

    func connect(_ address: String) async {
        guard !isBusy else { return }
        await perform { [service] in await service.connect(address: address.trimmed) }
        await devices.refresh()
    }

    private func perform(_ action: () async -> Result<String, ToolError>) async {
        isBusy = true
        message = nil
        switch await action() {
        case let .success(text):
            message = text
            failed = false
        case let .failure(error):
            message = error.localizedDescription
            failed = true
        }
        isBusy = false
    }
}
