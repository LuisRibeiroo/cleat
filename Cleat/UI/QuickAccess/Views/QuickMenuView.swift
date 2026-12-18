import SwiftUI

/// The quick menu of the floating Cleat: acts on the Run of the shown tab, else on the last one.
/// With more than one active or failed Run it has a tab for each.
struct QuickMenuView: View {
    let model: QuickAccessViewModel
    /// Tells the panel how tall the menu is.
    var heightChanged: (CGFloat) -> Void = { _ in }

    var body: some View {
        VStack(spacing: 0) {
            if model.hasTabs { QuickMenuTabStripView(model: model) }
            header
            VStack(alignment: .leading, spacing: Spacing.small) { actions }
                .padding(Spacing.medium)
                .frame(maxWidth: .infinity, alignment: .leading)
            Divider().overlay(Palette.line)
            footer
        }
        .frame(width: LayoutSize.quickMenuWidth)
        .nauticalSurface()
        .tint(Palette.accent)
        .clipShape(RoundedRectangle(cornerRadius: Radius.popover))
        .task(id: model.projectID) {
            await model.loadIcon()
            await model.loadLogHistory()
        }
        .task(id: model.listedRuns.map(\.id)) { await model.loadTabIcons() }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heightChanged($0) }
    }

    @ViewBuilder
    private var header: some View {
        switch model.target {
        case let .active(run):
            runHeader(run)
        case let .failed(run) where model.hasTabs:
            runHeader(run)
        case let .failed(run):
            QuickMenuHeaderView(
                title: "\(run.title) failed", subtitle: run.state.title, icon: model.icon, dot: StateStyle.failed)
        case let .last(last):
            QuickMenuHeaderView(
                title: "Last Run · \(last.title)", subtitle: last.deviceName.map { "on \($0)" } ?? "No Device", icon: model.icon)
        case .none:
            QuickMenuHeaderView(title: "Nothing has run yet", subtitle: "Add a Project, then run it from Cleat")
        }
    }

    private func runHeader(_ run: Run) -> some View {
        QuickMenuRunHeaderView(
            run: run, icon: model.icon,
            topPadding: model.hasTabs ? LayoutSize.quickMenuTabPadding : Spacing.medium + 2)
    }

    @ViewBuilder
    private var actions: some View {
        switch model.target {
        case let .active(run): QuickMenuRunView(run: run, model: model)
        case let .failed(run): QuickMenuFailedView(run: run, model: model)
        case .last: QuickMenuLastRunView(model: model)
        case .none:
            Button("Open Cleat", systemImage: "arrow.up.right") {
                model.openWindow()
                model.isMenuOpen = false
            }
            .buttonStyle(.hoverProminent)
            .controlSize(.large)
        }
    }

    /// A text button with room around it for the wash; it also closes the menu.
    private func footerButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            action()
            model.isMenuOpen = false
        } label: {
            Text(title).padding(.horizontal, Spacing.tiny).padding(.vertical, Spacing.tiny)
        }
    }

    private var footer: some View {
        HStack {
            footerButton("Open Cleat") { model.openWindow() }
            Spacer()
            footerButton("Settings…") { model.openSettings() }
        }
        .buttonStyle(.hoverPlain())
        .font(.callout)
        .padding(.horizontal, Spacing.medium)
        .padding(.vertical, Spacing.small + 2)
    }
}
