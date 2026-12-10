enum SidebarSection: String, CaseIterable, Identifiable {
    case devices
    case projects
    case logs

    var id: String { rawValue }

    var title: String {
        switch self {
        case .devices: "Devices"
        case .projects: "Projects"
        case .logs: "Logs"
        }
    }

    var symbol: String {
        switch self {
        case .devices: "iphone"
        case .projects: "folder"
        case .logs: "text.alignleft"
        }
    }
}
