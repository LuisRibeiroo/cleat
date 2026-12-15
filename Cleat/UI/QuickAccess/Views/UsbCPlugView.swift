import SwiftUI

/// The end of a USB-C cable, seen from above and pointing left, away from a Cleat on the right
/// edge: a collar at the tip and the dark overmold the cable enters. Both have the white outline
/// of the Cleat, so they read over dark windows too.
struct UsbCPlugView: View {
    let metrics: HandleMetrics

    var body: some View {
        HStack(spacing: 0) {
            collar
            overmold
        }
    }

    private var overmold: some View {
        RoundedRectangle(cornerRadius: 3.5 * metrics.scale)
            .fill(Palette.plugOvermold)
            .overlay(RoundedRectangle(cornerRadius: 3.5 * metrics.scale).stroke(Palette.handleOutline, lineWidth: 1.5))
            .frame(width: metrics.overmold.width, height: metrics.overmold.height)
    }

    private var collar: some View {
        RoundedRectangle(cornerRadius: 1.5)
            .fill(Palette.plugCollar)
            .overlay(RoundedRectangle(cornerRadius: 1.5).stroke(Palette.handleOutline, lineWidth: 1.5))
            .frame(width: metrics.collar.width, height: metrics.collar.height)
    }
}
