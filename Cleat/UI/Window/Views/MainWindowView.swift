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
        @Bindable var tools = app.deviceTools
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
                CaptureNoticeBanner(model: app.deviceTools)
                detail.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .navigationTitle(app.navigation.section.title)
        }
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first else { return false }
            return app.deviceTools.openBuild(url.path(percentEncoded: false))
        }
        .sheet(item: $tools.sheet) { sheet in
            DeviceToolSheet(sheet: sheet, model: app.deviceTools)
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch app.navigation.section {
        case .devices:
            DevicesView(
                model: app.devicesModel, actions: app.deviceActions,
                newSimulator: app.newSimulator, newEmulator: app.newEmulator, tools: app.deviceTools)
        case .projects: ProjectsView(model: app.projectsModel, runs: app.runsModel, tools: app.deviceTools)
        case .logs: LogsView(model: app.logsModel, runs: app.runsModel)
        }
    }
}
