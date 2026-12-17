import SwiftUI

extension ToolPathsViewModel {
    /// Green when the tool works, red when it does not, amber while it is missing.
    func statusColor(for kind: ToolKind) -> Color {
        if value(kind).isEmpty { return StateStyle.pending }
        return switch checks[kind] ?? .unchecked {
        case .ok: StateStyle.active
        case .failed: StateStyle.failed
        case .unchecked, .checking: StateStyle.inactive
        }
    }
}
