import SwiftUI

/// The popover of the menu bar item (ADR-0008): a petrol header, then Runs, Recordings and
/// Devices over the sand, then Settings and Quit.
struct MenuContentView: View {
    let model: MenuViewModel
    let quickAccess: QuickAccessViewModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(spacing: 0) {
            MenuHeaderView(model: model, openCleat: openCleat)
            MenuBodyView(model: model, openCleat: openCleat)
            Divider()
            MenuFooterView(quickAccess: quickAccess, updates: model.sources.updates)
        }
        .frame(width: LayoutSize.popoverWidth)
        .nauticalSurface()
        .tint(Palette.accent)
        .background(PopoverOpenObserver { Task { await model.opened() } })
    }

    private func openCleat() {
        openWindow(id: SceneID.main)
        NSApp.activate()
        PopoverWindow.dismiss()
    }
}
