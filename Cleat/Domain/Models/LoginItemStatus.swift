/// Whether macOS opens Cleat when the user signs in.
enum LoginItemStatus: Equatable {
    case off
    case on
    /// Registered, but switched off in System Settings until the user allows it there.
    case needsApproval
}
