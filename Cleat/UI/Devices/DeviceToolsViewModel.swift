import AppKit
import Observation

/// Captures, installs, launches and deep links, from any section of the window.
@MainActor
@Observable
final class DeviceToolsViewModel {
    enum Sheet: Identifiable {
        case wireless
        case install(BuildArtifact)
        case launch(Device)
        case appLogs(Device)
        case deepLink(Device?, Project?)

        var id: String {
            switch self {
            case .wireless: "wireless"
            case let .install(artifact): "install \(artifact.path)"
            case let .launch(device): "launch \(device.id)"
            case let .appLogs(device): "logs \(device.id)"
            case let .deepLink(device, project): "link \(device?.id ?? "") \(project?.name ?? "")"
            }
        }
    }

    /// The outcome of a capture, shown until dismissed.
    struct Notice: Equatable {
        var text: String
        var file: URL?
    }

    var sheet: Sheet?
    var notice: Notice?
    private(set) var capturing: Set<Device.ID> = []

    let services: Services
    private let recordings: RecordingRepository

    struct Services {
        let tools: any ToolInvoking
        let runner: any ProcessRunning
        let settings: SettingsRepository
        let devices: DeviceRepository
        let links: DeepLinkRepository
        let projects: ProjectRepository
        let deviceLogs: DeviceLogRepository
        let navigation: WindowNavigation
    }

    init(services: Services, recordings: RecordingRepository) {
        self.services = services
        self.recordings = recordings
        recordings.onFinish = { [weak self] result in
            self?.finished(result)
            if case let .success(file) = result { self?.reveal(file) }
        }
    }

    func recording(on device: Device.ID) -> Recording? {
        recordings.recording(on: device)
    }

    func isCapturing(_ device: Device.ID) -> Bool {
        capturing.contains(device)
    }

    func screenshot(_ device: Device) async {
        guard capturing.insert(device.id).inserted else { return }
        let service = ScreenshotService(tools: services.tools)
        finished(await service.capture(device, into: folder))
        capturing.remove(device.id)
    }

    func toggleRecording(_ device: Device) async {
        if let recording = recordings.recording(on: device.id) {
            await recordings.stop(recording)
        } else if case let .failure(error) = await recordings.start(device, into: folder) {
            notice = Notice(text: error.localizedDescription)
        }
    }

    func showDeviceLogs(_ device: Device) {
        services.deviceLogs.open(.wholeDevice, on: device)
        showLogsSection()
    }

    func showLogsSection() {
        sheet = nil
        services.navigation.section = .logs
    }

    func reveal(_ file: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([file])
    }

    func chooseBuild() {
        guard let path = FilePickerService.pickBuild() else { return }
        if !openBuild(path) { notice = Notice(text: "Choose an .apk, .aab, .app or .ipa file.") }
    }

    /// For the picker and for files dropped on the window.
    @discardableResult
    func openBuild(_ path: String) -> Bool {
        guard let artifact = ArtifactReader.artifact(at: path) else { return false }
        sheet = .install(artifact)
        return true
    }

    private var folder: String { services.settings.settings.captureFolder }

    /// A saved capture also goes to the clipboard, as a file.
    private func finished(_ result: Result<URL, ToolError>) {
        switch result {
        case let .success(file):
            ClipboardService.copy(file: file)
            notice = Notice(text: "Saved \(file.lastPathComponent) and copied it.", file: file)
        case let .failure(error):
            notice = Notice(text: error.localizedDescription)
        }
    }
}
