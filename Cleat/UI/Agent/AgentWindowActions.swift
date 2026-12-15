/// How `cleat open` brings a screen of the app forward. The scenes are opened from SwiftUI, so
/// the app wires these once they exist.
struct AgentWindowActions {
    var openWindow: () -> Void = {}
    var openSettings: () -> Void = {}
}
