import SwiftUI

/// A Device's state: shape and text, with the color only repeating it.
struct DeviceStateView: View {
    let state: Device.State

    var body: some View {
        Label {
            Text(state.title)
        } icon: {
            Image(systemName: state.symbol).foregroundStyle(state.tint)
        }
        .font(.caption)
        .foregroundStyle(state.tint == StateStyle.inactive ? .secondary : .primary)
        .fixedSize()
    }
}
