import SwiftUI

/// A Device's state: shape and text, with the color only repeating it.
struct DeviceStateView: View {
    let state: Device.State
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isChanging: Bool { state == .booting || state == .shuttingDown }

    var body: some View {
        Label {
            Text(state.title).contentTransition(.opacity)
        } icon: {
            Image(systemName: state.symbol).foregroundStyle(state.tint)
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.pulse, isActive: isChanging && !reduceMotion)
        }
        .animation(Motion.state, value: state)
        .font(.caption)
        .foregroundStyle(state.tint == StateStyle.inactive ? .secondary : .primary)
        .fixedSize()
    }
}
