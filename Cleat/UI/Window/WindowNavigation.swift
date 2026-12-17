import Observation

/// Which section the main window shows, and which category Settings does.
@MainActor
@Observable
final class WindowNavigation {
    var section = LaunchOptions.current.section.flatMap(SidebarSection.init) ?? .devices
    var settingsCategory = LaunchOptions.current.settingsCategory.flatMap(SettingsCategory.init) ?? .general
}
