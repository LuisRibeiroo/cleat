import SwiftUI

/// Why the last change in Settings did not work, when it did not.
struct SettingsProblemView: View {
    let message: String?

    var body: some View {
        if let message {
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(StateStyle.failed)
                .textSelection(.enabled)
        }
    }
}
