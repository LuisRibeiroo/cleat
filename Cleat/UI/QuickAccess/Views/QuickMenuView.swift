import SwiftUI

/// The quick menu of the floating Cleat: acts on the active Run, else on the last one.
struct QuickMenuView: View {
    let model: QuickAccessViewModel
    /// Tells the panel how tall the menu is.
    var heightChanged: (CGFloat) -> Void = { _ in }

    var body: some View {
        VStack(spacing: 0) {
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
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heightChanged($0) }
    }

    @ViewBuilder
    private var header: some View {
        switch model.target {
        case let .active(run):
            QuickMenuRunHeaderView(run: run, icon: model.icon)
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
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
    }

    private var footer: some View {
        HStack {
            Button("Open Cleat") {
                model.openWindow()
                model.isMenuOpen = false
            }
            Spacer()
            Button("Settings…") {
                model.openSettings()
                model.isMenuOpen = false
            }
        }
        .buttonStyle(.plain)
        .font(.callout)
        .padding(.horizontal, Spacing.medium + Spacing.tiny)
        .padding(.vertical, Spacing.small + 2)
    }
}
