import Observation

/// Chooses the app whose logs to read.
@MainActor
@Observable
final class AppLogsViewModel {
    struct ProjectApp: Identifiable, Hashable {
        var name: String
        var detail: String
        var source: DeviceLogSource
        var projectID: Project.ID
        var id: DeviceLogSource { source }
    }

    let device: Device
    var selected: DeviceLogSource?
    private(set) var apps: Command<[InstalledApp], ToolError>
    let projectApps: [ProjectApp]

    private let logs: DeviceLogRepository

    init(device: Device, projects: [Project], service: AppService, logs: DeviceLogRepository) {
        self.device = device
        self.logs = logs
        apps = Command { await service.apps(on: device) }
        projectApps = projects.flatMap { Self.apps(of: $0, on: device) }
    }

    var installed: [InstalledApp] { apps.value ?? [] }

    /// A native iPhone app cannot be attached to, only relaunched.
    var relaunches: Bool {
        guard device.platform == .ios, device.kind == .physical else { return false }
        if case .app = selected { return true }
        return false
    }

    func load() async {
        await apps.execute()
    }

    /// False when there is nothing to show.
    func show() -> Bool {
        guard let selected, selected.isAvailable(on: device) else { return false }
        logs.open(selected, on: device, of: projectApps.first { $0.source == selected }?.projectID)
        return true
    }

    /// Flutter Projects go through `flutter logs`; native Android ones by the application IDs
    /// their builds wrote.
    static func apps(of project: Project, on device: Device) -> [ProjectApp] {
        if project.stacks.contains(.flutter) {
            return [ProjectApp(name: project.name, detail: "flutter logs", source: .flutter(project), projectID: project.id)]
        }
        guard device.platform == .android else { return [] }
        let identifiers = project.androidModules.flatMap { module in
            AndroidDriver.applicationIDs(
                in: "\(project.path)/\(module.replacingOccurrences(of: ":", with: "/"))/build/outputs/apk")
        }
        return Set(identifiers).sorted().map {
            ProjectApp(
                name: project.name, detail: $0, source: .app(id: $0, name: project.name), projectID: project.id)
        }
    }
}
