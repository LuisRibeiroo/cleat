import SwiftUI

/// The view of one `DeviceToolsViewModel.Sheet`.
struct DeviceToolSheet: View {
    let sheet: DeviceToolsViewModel.Sheet
    let model: DeviceToolsViewModel

    var body: some View {
        let services = model.services
        let apps = AppService(tools: services.tools, runner: services.runner, settings: services.settings)
        NavigationStack {
            switch sheet {
            case .wireless:
                WirelessView(model: WirelessViewModel(
                    service: WirelessService(tools: services.tools), devices: services.devices))
            case let .install(artifact):
                InstallView(model: InstallViewModel(artifact: artifact, services: services))
            case let .launch(device):
                LaunchAppView(model: LaunchAppViewModel(device: device, service: apps))
            case let .appLogs(device):
                AppLogsView(
                    model: AppLogsViewModel(
                        device: device, projects: services.projects.projects, service: apps,
                        logs: services.deviceLogs),
                    opened: model.showLogsSection)
            case let .deepLink(device, project):
                DeepLinkView(model: DeepLinkViewModel(device: device, project: project, services: services))
            }
        }
        .frame(width: LayoutSize.sheetWidth, height: LayoutSize.tallSheetHeight)
    }
}
