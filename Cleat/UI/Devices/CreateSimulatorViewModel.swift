import Observation

@MainActor
@Observable
final class CreateSimulatorViewModel {
    var name = ""
    var runtimeID = "" {
        didSet { if !deviceTypes.contains(where: { $0.id == deviceTypeID }) { deviceTypeID = deviceTypes.first?.id ?? "" } }
    }
    var deviceTypeID = ""
    private(set) var runtimes: [SimulatorRuntime] = []
    private(set) var loadError: String?
    private(set) var createError: String?
    private(set) var isCreating = false

    private let service: VirtualDeviceService
    private let repository: DeviceRepository

    init(service: VirtualDeviceService, repository: DeviceRepository) {
        self.service = service
        self.repository = repository
    }

    var deviceTypes: [SimulatorDeviceType] {
        runtimes.first { $0.id == runtimeID }?.supportedDeviceTypes ?? []
    }

    var canCreate: Bool {
        !name.trimmed.isEmpty && !runtimeID.isEmpty && !deviceTypeID.isEmpty && !isCreating
    }

    func load() async {
        createError = nil
        switch await service.runtimes() {
        case let .success(found):
            // Single-device runtimes (e.g. foldables) go last, so the default is the full one.
            runtimes = found.sorted { $0.supportedDeviceTypes.count > $1.supportedDeviceTypes.count }
                .sorted { $0.version.compare($1.version, options: .numeric) == .orderedDescending }
            runtimeID = runtimes.first?.id ?? ""
            loadError = runtimes.isEmpty ? "No iOS Simulator runtime is installed." : nil
        case let .failure(error):
            loadError = error.localizedDescription
        }
    }

    /// True when the Simulator was created.
    func create() async -> Bool {
        guard canCreate else { return false }
        isCreating = true
        defer { isCreating = false }
        let result = await service.createSimulator(name: name.trimmed, deviceType: deviceTypeID, runtime: runtimeID)
        if case let .failure(error) = result {
            createError = error.localizedDescription
            return false
        }
        name = ""
        await repository.refresh()
        return true
    }
}
