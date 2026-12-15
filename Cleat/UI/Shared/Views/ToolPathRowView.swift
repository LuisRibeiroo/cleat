import SwiftUI

/// One Tool Path: value, picker, check result and suggestion.
struct ToolPathRowView: View {
    let kind: ToolKind
    let model: ToolPathsViewModel
    @State private var draft = ""
    @FocusState private var isEditing: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.tiny) {
            HStack(spacing: Spacing.small) {
                Circle().fill(dotColor).frame(width: LayoutSize.statusDot, height: LayoutSize.statusDot)
                    .accessibilityHidden(true)
                Text(kind.title).fontWeight(.semibold)
            }
            HStack {
                TextField(kind.title, text: $draft, prompt: Text("Not set"))
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .monospaced()
                    .focused($isEditing)
                    .help(model.value(kind))
                    .onSubmit(commit)
                Button("Choose…", systemImage: "folder", action: choose)
                    .labelStyle(.iconOnly)
                    .help("Choose \(kind.title)")
            }
            status
            suggestion
        }
        .onAppear { draft = model.value(kind) }
        .onChange(of: model.value(kind)) { _, value in draft = value }
        .onChange(of: isEditing) { _, editing in if !editing { commit() } }
    }

    /// Green when the tool works, red when it does not, amber while it is missing.
    private var dotColor: Color {
        if model.value(kind).isEmpty { return StateStyle.pending }
        switch model.checks[kind] ?? .unchecked {
        case .ok: return StateStyle.active
        case .failed: return StateStyle.failed
        case .unchecked, .checking: return StateStyle.inactive
        }
    }

    private func commit() {
        Task { await model.setValue(kind, draft) }
    }

    private func choose() {
        guard let path = FilePickerService.pick(folder: kind.isFolder, startingAt: model.value(kind)) else { return }
        draft = path
        commit()
    }

    @ViewBuilder
    private var status: some View {
        if model.value(kind).isEmpty {
            statusLine("Not found: \(kind.disabledFeatures).", symbol: "minus.circle", style: .secondary)
            if let hint = kind.installHint {
                Text("Install with `\(hint)`").font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
            }
        } else {
            switch model.checks[kind] ?? .unchecked {
            case .unchecked: EmptyView()
            case .checking: ProgressView().controlSize(.small)
            case let .ok(version):
                statusLine(sourced(version), symbol: "checkmark.circle.fill", style: StateStyle.active)
            case let .failed(message):
                statusLine(message, symbol: "xmark.octagon.fill", style: StateStyle.failed)
            }
        }
    }

    private func sourced(_ version: String) -> String {
        guard let source = model.sources[kind] else { return version }
        return "\(version) · from \(source)"
    }

    private func statusLine(_ text: String, symbol: String, style: Color) -> some View {
        Label {
            Text(text).foregroundStyle(.secondary).textSelection(.enabled).lineLimit(3)
        } icon: {
            Image(systemName: symbol).foregroundStyle(style)
                .accessibilityLabel(style == StateStyle.failed ? "Invalid" : "Valid")
        }
        .font(.caption)
    }

    @ViewBuilder
    private var suggestion: some View {
        if let found = model.suggestions[kind] {
            HStack {
                Text("Detected \(found.path) (\(found.source))")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(2).textSelection(.enabled)
                Spacer()
                Button("Use") { Task { await model.accept(kind) } }
                    .controlSize(.small)
            }
        }
    }
}
