import Observation

struct DeviceConfirmation: Identifiable, Equatable {
    var action: DeviceAction
    var device: Device

    var id: String { "\(action.rawValue)-\(device.id)" }
}

/// Pending state and errors of lifecycle actions, per Device row.
@MainActor
@Observable
final class DeviceActionsViewModel {
    var confirmation: DeviceConfirmation?

    private var commands: [Device.ID: Command<Void, ToolError>] = [:]
    private var actions: [Device.ID: DeviceAction] = [:]
    private let service: VirtualDeviceService
    private let repository: DeviceRepository

    init(service: VirtualDeviceService, repository: DeviceRepository) {
        self.service = service
        self.repository = repository
    }

    /// Set while an action runs on the Device.
    func progress(for id: Device.ID) -> String? {
        commands[id]?.isRunning == true ? actions[id]?.progressTitle : nil
    }

    func error(for id: Device.ID) -> String? {
        commands[id]?.error?.localizedDescription
    }

    func dismissError(for id: Device.ID) {
        commands[id]?.reset()
    }

    /// Runs `action`, or asks for confirmation first when it destroys data.
    func request(_ action: DeviceAction, on device: Device) async {
        guard progress(for: device.id) == nil else { return }
        if action.needsConfirmation {
            confirmation = DeviceConfirmation(action: action, device: device)
        } else {
            await run(action, on: device)
        }
    }

    func confirm(_ confirmation: DeviceConfirmation) async {
        self.confirmation = nil
        await run(confirmation.action, on: confirmation.device)
    }

    private func run(_ action: DeviceAction, on device: Device) async {
        let command = Command<Void, ToolError> { [service, repository] in
            let result = await service.perform(action, on: device)
            await repository.refresh()
            return result
        }
        commands[device.id] = command
        actions[device.id] = action
        await command.execute()
    }
}
