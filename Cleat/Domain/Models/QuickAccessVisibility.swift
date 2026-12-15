/// When the floating Cleat is on screen.
enum QuickAccessVisibility: String, Codable, CaseIterable, Identifiable, Sendable {
    case whileRunning, always, off

    var id: Self { self }

    var title: String {
        switch self {
        case .whileRunning: "While a Run is active"
        case .always: "Always"
        case .off: "Off"
        }
    }

    func isShown(hasActiveRun: Bool) -> Bool {
        switch self {
        case .whileRunning: hasActiveRun
        case .always: true
        case .off: false
        }
    }
}
