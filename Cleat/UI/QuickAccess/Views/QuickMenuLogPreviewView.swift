import SwiftUI

/// The last lines of a log, on a card. Over it the pointer shows how to open the full log; a
/// click anywhere on it does.
struct QuickMenuLogPreviewView: View {
    let lines: [LogLine]
    let open: () -> Void
    @State private var isHovering = startsHovering

    /// `--quick-access-state=menu-hover` shows it as with the pointer over it.
    private static var startsHovering: Bool {
        #if DEBUG
        LaunchOptions.current.quickAccessState == "menu-hover"
        #else
        false
        #endif
    }

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(lines) { line in
                    QuickMenuLogLineView(line: line)
                }
            }
            .padding(.horizontal, Spacing.small + 2)
            .frame(
                maxWidth: .infinity,
                minHeight: CGFloat(LayoutSize.logPreviewLines) * LayoutSize.logPreviewRow,
                maxHeight: CGFloat(LayoutSize.logPreviewLines) * LayoutSize.logPreviewRow,
                alignment: .bottomLeading)
            .padding(.vertical, Spacing.small)
            .contentShape(Rectangle())
            .overlay { if isHovering { hoverOverlay } }
        }
        .buttonStyle(.plain)
        .nauticalCard()
        .onAlwaysActiveHover { isHovering = $0 }
        .animation(.easeOut(duration: 0.15), value: isHovering)
        .accessibilityLabel("Show full log")
        .accessibilityValue(lines.last?.text ?? "")
    }

    private var hoverOverlay: some View {
        ZStack {
            Rectangle().fill(Palette.paper.opacity(0.8))
            Label("Show full log", systemImage: "arrow.up.left.and.arrow.down.right")
                .font(.callout.weight(.semibold))
                .foregroundStyle(Palette.onAccent)
                .padding(.horizontal, Spacing.medium)
                .padding(.vertical, Spacing.small - 1)
                .background(Palette.accent, in: Capsule())
        }
        .clipShape(RoundedRectangle(cornerRadius: Radius.control))
        .transition(.opacity)
    }
}
