import SwiftUI

/// The tab of one Run: its app, where it runs and its state. A failed one turns red and can be
/// dismissed from here; with the pointer over it, also run again, without switching to it.
struct QuickMenuTabView: View {
    let run: Run
    let icon: NSImage?
    let width: CGFloat
    let isSelected: Bool
    let select: () -> Void
    let rerun: () -> Void
    let dismiss: () -> Void
    @State private var isHovering = startsHovering

    /// `--quick-access-state=menu-tab-hover` shows failed tabs as with the pointer over them.
    private static var startsHovering: Bool {
        #if DEBUG
        LaunchOptions.current.quickAccessState == "menu-tab-hover"
        #else
        false
        #endif
    }

    private var isFailed: Bool { run.isUndismissedFailure }
    private var showsActions: Bool { isFailed && isHovering }
    /// What tells two Runs of a Project apart.
    private var place: String { run.device?.name ?? run.configuration.name }

    var body: some View {
        ZStack(alignment: .trailing) {
            Button(action: select) { label }
                .buttonStyle(.hoverPlain(in: RoundedRectangle(cornerRadius: Radius.control)))
                .help(run.title)
                .accessibilityLabel("\(run.project.name), \(place), \(run.state.title)")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            if showsActions {
                actions.transition(.opacity)
            } else if isFailed {
                QuickMenuTabButtonView(
                    title: "Dismiss", systemImage: "xmark", size: LayoutSize.quickMenuTabClose, action: dismiss)
                    .padding(.trailing, Spacing.tiny + 1)
                    .transition(.opacity)
            }
        }
        .animation(Motion.hover, value: showsActions)
        .animation(Motion.state, value: isSelected)
        .animation(Motion.state, value: isFailed)
        .onAlwaysActiveHover { isHovering = $0 }
    }

    private var label: some View {
        HStack(spacing: Spacing.tiny) {
            QuickMenuIconView(image: icon, size: LayoutSize.quickMenuTabIcon)
                .overlay(alignment: .topTrailing) { if isFailed { badge } }
            VStack(alignment: .leading, spacing: 0) {
                Text(run.project.name).font(.caption.weight(.semibold)).foregroundStyle(Palette.onPetrol)
                Text(place).font(.caption2).foregroundStyle(Palette.onPetrolSecondary)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .opacity(showsActions ? 0 : 1)
            if isFailed {
                // Room for the dismiss button laid over it.
                Color.clear.frame(width: LayoutSize.quickMenuTabClose, height: 1)
            } else {
                Circle().fill(run.state.style).frame(width: LayoutSize.quickMenuTabDot, height: LayoutSize.quickMenuTabDot)
            }
        }
        .padding(.horizontal, Spacing.tiny + 1)
        .frame(width: width, height: LayoutSize.quickMenuTabHeight)
        .background(fill, in: shape)
        .overlay(shape.strokeBorder(stroke))
        .contentShape(shape)
    }

    private var badge: some View {
        Image(systemName: "exclamationmark.circle.fill")
            .resizable()
            .foregroundStyle(Palette.onTile, StateStyle.failed)
            .frame(width: LayoutSize.quickMenuTabBadge, height: LayoutSize.quickMenuTabBadge)
            .offset(x: Spacing.tiny, y: -Spacing.tiny)
    }

    private var actions: some View {
        HStack(spacing: Spacing.small) {
            QuickMenuTabButtonView(
                title: "Run again", systemImage: "arrow.clockwise", size: LayoutSize.quickMenuTabAction,
                fill: Palette.onTile, ink: Palette.handleBody, action: rerun)
            QuickMenuTabButtonView(
                title: "Dismiss", systemImage: "xmark", size: LayoutSize.quickMenuTabAction, action: dismiss)
        }
        // Centered in what is left of the tab beside the icon.
        .frame(width: width - LayoutSize.quickMenuTabIcon - Spacing.small)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Radius.control) }

    private var fill: Color {
        if isFailed { return StateStyle.failed.opacity(isSelected || isHovering ? Tint.tabFailedActive : Tint.tabFailed) }
        return isSelected ? Palette.petrolRaised : Palette.onTile.opacity(Tint.tab)
    }

    private var stroke: Color {
        if isFailed { return StateStyle.failed.opacity(isSelected ? 1 : Tint.tabFailedStroke) }
        return isSelected ? Palette.onPetrol.opacity(Tint.tabStroke) : .clear
    }
}
