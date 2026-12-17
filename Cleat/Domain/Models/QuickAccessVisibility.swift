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

    /// A failed Run that was not dismissed keeps it on screen like an active one.
    func isShown(hasActiveRun: Bool, hasFailure: Bool = false) -> Bool {
        switch self {
        case .whileRunning: hasActiveRun || hasFailure
        case .always: true
        case .off: false
        }
    }
}
