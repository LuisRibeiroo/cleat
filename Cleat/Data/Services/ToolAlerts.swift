import Observation

/// Tools whose saved Tool Path stopped existing, shown as a banner (US-003).
@MainActor
@Observable
final class ToolAlerts {
    private(set) var missing: [ToolKind] = []

    func report(_ kind: ToolKind) {
        if !missing.contains(kind) { missing.append(kind) }
    }

    func resolve(_ kind: ToolKind) {
        missing.removeAll { $0 == kind }
    }

    func dismissAll() {
        missing = []
    }
}
