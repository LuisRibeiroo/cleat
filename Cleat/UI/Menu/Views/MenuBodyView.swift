import SwiftUI

/// Runs, Recordings and Devices. It is as tall as its content up to a limit, then scrolls with no
/// scroll bar: a fade at the bottom says there is more.
struct MenuBodyView: View {
    let model: MenuViewModel
    let openCleat: () -> Void
    @State private var height: CGFloat = 0
    @State private var hasMoreBelow = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                MenuRunsSection(model: model, openWindow: openCleat)
                MenuRecordingsSection(model: model)
                MenuDevicesSection(model: model, openCleat: openCleat)
            }
            .padding(.bottom, Spacing.small)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { resize(to: $0) }
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize)
        .onScrollGeometryChange(for: Bool.self) { $0.contentSize.height - $0.visibleRect.maxY > 1 } action: {
            hasMoreBelow = $1
        }
        .overlay(alignment: .bottom) {
            if hasMoreBelow { MenuFadeView() }
        }
        .frame(height: min(height, LayoutSize.popoverMaxBodyHeight))
    }

    /// The first size is taken at once; later ones move with the section that caused them.
    private func resize(to new: CGFloat) {
        withAnimation(height == 0 ? nil : Motion.resolve(Motion.expand, reduced: reduceMotion)) { height = new }
    }
}
