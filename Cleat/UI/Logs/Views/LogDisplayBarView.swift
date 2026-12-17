import SwiftUI

/// Under the lines of a log: line wrapping and text size.
struct LogDisplayBarView: View {
    @Bindable var model: LogsViewModel

    var body: some View {
        HStack(spacing: Spacing.small) {
            Toggle("Wrap Lines", isOn: $model.wrapsLines)
                .toggleStyle(.checkbox)
                .help("Continue long lines on the next row instead of cutting them")
            Spacer()
            Button("Smaller Text", systemImage: "textformat.size.smaller") { model.zoom(by: -1) }
                .keyboardShortcut("-", modifiers: .command)
                .disabled(!model.canShrinkText)
                .help("Smaller text (⌘−)")
            Text("\(model.display.fontSize) pt")
                .font(.caption).monospacedDigit().foregroundStyle(.secondary)
            Button("Larger Text", systemImage: "textformat.size.larger") { model.zoom(by: 1) }
                .keyboardShortcut("+", modifiers: .command)
                .disabled(!model.canEnlargeText)
                .help("Larger text (⌘+)")
        }
        .labelStyle(.iconOnly)
        .controlSize(.small)
        .padding(.horizontal, Spacing.small)
        .padding(.vertical, Spacing.tiny)
        .background(unshiftedShortcut)
    }

    /// ⌘= is the key of ⌘+ without Shift. A shortcut needs a button, so this one is invisible.
    private var unshiftedShortcut: some View {
        Button("Larger Text") { model.zoom(by: 1) }
            .keyboardShortcut("=", modifiers: .command)
            .opacity(0)
            .accessibilityHidden(true)
    }
}
