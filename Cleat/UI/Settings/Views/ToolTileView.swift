import SwiftUI

/// One Tool Path at a glance; a click opens its field, check result and suggestion.
struct ToolTileView: View {
    let kind: ToolKind
    let model: ToolPathsViewModel
    @State private var isEditing = false

    var body: some View {
        Button { isEditing = true } label: { tile }
            .buttonStyle(.hoverPlain(in: RoundedRectangle(cornerRadius: Radius.control)))
            .popover(isPresented: $isEditing) {
                ToolPathRowView(kind: kind, model: model)
                    .frame(width: LayoutSize.argumentsEditorWidth)
                    .padding(Spacing.medium)
            }
    }

    private var tile: some View {
        VStack(alignment: .leading, spacing: Spacing.tiny) {
            HStack(spacing: Spacing.small) {
                Circle().fill(model.statusColor(for: kind))
                    .frame(width: LayoutSize.statusDot, height: LayoutSize.statusDot)
                    .accessibilityHidden(true)
                Text(kind.title).fontWeight(.semibold).lineLimit(1)
                Spacer(minLength: 0)
            }
            Text(state).font(.caption).lineLimit(1)
            HStack(spacing: Spacing.small) {
                Text(model.value(kind).isEmpty ? "Not set" : model.value(kind))
                    .font(.caption2).monospaced().foregroundStyle(.secondary)
                    .lineLimit(1).truncationMode(.middle)
                Spacer(minLength: Spacing.tiny)
                Text(model.value(kind).isEmpty ? "Choose…" : "Change…")
                    .font(.caption.weight(.medium)).foregroundStyle(Palette.accent)
            }
        }
        .padding(Spacing.medium - 2)
        .nauticalCard(radius: Radius.control)
        .contentShape(Rectangle())
        .help(model.value(kind))
    }

    private var state: String {
        if model.suggestions[kind] != nil { return "New path found" }
        if model.value(kind).isEmpty { return "Missing" }
        return switch model.checks[kind] ?? .unchecked {
        // `flutter --version` goes on about its channel and repository.
        case let .ok(version): version.components(separatedBy: " • ").first ?? version
        case .failed: "Not working"
        case .checking: "Checking…"
        case .unchecked: ""
        }
    }
}
