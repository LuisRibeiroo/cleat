import SwiftUI

struct MainWindowView: View {
    let app: AppEnvironment
    @State private var selection = LaunchOptions.current.section.flatMap(SidebarSection.init) ?? .devices

    var body: some View {
        Group {
            if app.settings.hasSavedSettings {
                content
            } else {
                OnboardingView(model: app.onboarding)
            }
        }
        .frame(minWidth: LayoutSize.windowMinWidth, minHeight: LayoutSize.windowMinHeight)
    }

    private var content: some View {
        NavigationSplitView {
            List(SidebarSection.allCases, selection: $selection) { section in
                Label(section.title, systemImage: section.symbol)
                    .tag(section)
            }
            .navigationSplitViewColumnWidth(LayoutSize.sidebarWidth)
        } detail: {
            VStack(spacing: 0) {
                ToolMissingBanner(alerts: app.alerts)
                detail.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .navigationTitle(selection.title)
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch selection {
        case .devices:
            DevicesView(
                model: app.devicesModel, actions: app.deviceActions,
                newSimulator: app.newSimulator, newEmulator: app.newEmulator)
        case .projects: ProjectsView(model: app.projectsModel)
        case .logs: LogsView(model: app.logsModel)
        }
    }
}
