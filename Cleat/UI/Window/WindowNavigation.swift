import Observation

/// Which section the main window shows.
@MainActor
@Observable
final class WindowNavigation {
    var section = LaunchOptions.current.section.flatMap(SidebarSection.init) ?? .devices
}
