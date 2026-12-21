import SwiftUI

/// The sheet of "Set Up Agents…".
struct AgentSetupView: View {
    @Bindable var model: AgentSetupViewModel
    let projectName: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            PaneScrollView {
                agent
                status
                Text("Opens a terminal in the Project's folder, where the agent asks you whether to create a separate CLEAT.md or add to an existing context file, and then edits it.")
                    .font(.caption).foregroundStyle(.secondary)
                Button("Copy Request Instead", systemImage: "doc.on.doc") { model.copyPrompt() }
                    .buttonStyle(.hoverAutomatic)
            }
            .navigationTitle("Set Up Agents · \(projectName)")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Open Terminal") { Task { await model.open.execute() } }
                        .disabled(!model.canOpen)
                }
            }
        }
        .frame(width: LayoutSize.sheetWidth, height: LayoutSize.tallSheetHeight)
        .task { await model.load() }
    }

    private var agent: some View {
        PaneSectionView(title: "Agent") {
            PaneRowView(title: "Agent") {
                Picker("Agent", selection: Binding(get: { model.kind }, set: { model.select($0) })) {
                    ForEach(AgentKind.allCases) { Text($0.title).tag($0) }
                }
                .paneControl()
            }
            PaneRowView(title: "Command") {
                TextField("Command", text: $model.command, prompt: Text("Path or command name"))
                    .textFieldStyle(.roundedBorder).paneControl()
            }
        }
    }

    @ViewBuilder
    private var status: some View {
        if model.isDetecting {
            HStack(spacing: Spacing.small) {
                ProgressView().controlSize(.small)
                Text("Looking for agents…").foregroundStyle(.secondary)
            }
        } else if let error = model.open.error {
            ToolErrorText(error: error)
        } else if model.copied {
            Label("Copied. Paste it into your agent, in the Project's folder.", systemImage: "checkmark.circle.fill")
                .foregroundStyle(StateStyle.active)
        } else if model.open.value != nil {
            Label("Opened in a terminal.", systemImage: "checkmark.circle.fill").foregroundStyle(StateStyle.active)
        } else if model.command.isEmpty {
            Text("\(model.kind.title) was not found. Enter its command, or copy the request.").foregroundStyle(.secondary)
        }
    }
}
