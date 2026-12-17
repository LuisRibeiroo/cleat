/// The categories of Settings, in the order of its sidebar.
enum SettingsCategory: String, CaseIterable, Identifiable {
    case general, floatingCleat, logs, capture, toolPaths, commandLine, updates

    var id: Self { self }

    var title: String {
        switch self {
        case .general: "General"
        case .floatingCleat: "Floating Cleat"
        case .logs: "Logs"
        case .capture: "Capture"
        case .toolPaths: "Tool Paths"
        case .commandLine: "Command line"
        case .updates: "Updates"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape.fill"
        case .floatingCleat: "rectangle.righthalf.inset.filled"
        case .logs: "text.alignleft"
        case .capture: "camera.fill"
        case .toolPaths: "wrench.and.screwdriver.fill"
        case .commandLine: "terminal.fill"
        case .updates: "arrow.down.circle.fill"
        }
    }
}
