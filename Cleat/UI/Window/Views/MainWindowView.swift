import SwiftUI

struct MainWindowView: View {
    @State private var selection: SidebarSection = .devices

    var body: some View {
        NavigationSplitView {
            List(SidebarSection.allCases, selection: $selection) { section in
                Label(section.title, systemImage: section.symbol)
                    .tag(section)
            }
            .navigationSplitViewColumnWidth(LayoutSize.sidebarWidth)
        } detail: {
            detail
                .navigationTitle(selection.title)
        }
        .frame(minWidth: LayoutSize.windowMinWidth, minHeight: LayoutSize.windowMinHeight)
    }

    @ViewBuilder
    private var detail: some View {
        switch selection {
        case .devices: DevicesView()
        case .projects: ProjectsView()
        case .logs: LogsView()
        }
    }
}
