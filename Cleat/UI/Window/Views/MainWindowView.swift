import SwiftUI

struct MainWindowView: View {
    let app: AppEnvironment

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
        @Bindable var navigation = app.navigation
        return NavigationSplitView {
            List(SidebarSection.allCases, selection: $navigation.section) { section in
                Label(section.title, systemImage: section.symbol)
                    .tag(section)
            }
            .navigationSplitViewColumnWidth(LayoutSize.sidebarWidth)
        } detail: {
            VStack(spacing: 0) {
                ToolMissingBanner(alerts: app.alerts)
                LeftoverRunsBanner(model: app.runsModel)
                detail.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .navigationTitle(app.navigation.section.title)
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch app.navigation.section {
        case .devices:
            DevicesView(
                model: app.devicesModel, actions: app.deviceActions,
                newSimulator: app.newSimulator, newEmulator: app.newEmulator)
        case .projects: ProjectsView(model: app.projectsModel, runs: app.runsModel)
        case .logs: LogsView(model: app.logsModel, runs: app.runsModel)
        }
    }
}
