import SwiftUI

struct ExtraArgumentsEditorView: View {
    let project: Project
    let configuration: RunConfiguration
    let runs: RunsViewModel
    @Binding var isPresented: Bool
    @State private var draft = ""

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Text("Extra Arguments").font(.headline)
            if let target = configuration.extraArgumentsTarget {
                Text("Added to the end of \(target), from the next start or restart.")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(3)
            }
            TextField("Extra Arguments", text: $draft, prompt: Text("e.g. --verbose"))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .monospaced()
                .onSubmit(save)
            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).foregroundStyle(StateStyle.failed)
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { isPresented = false }
                    .keyboardShortcut(.cancelAction)
                Button("Save", action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(runs.extraArgumentsProblem(draft) != nil)
            }
        }
        .padding(Spacing.medium)
        .frame(width: LayoutSize.argumentsEditorWidth)
        .onAppear { draft = runs.extraArguments(for: configuration, of: project) }
    }

    private var problem: String? {
        runs.extraArgumentsProblem(draft) ?? runs.extraArgumentsError
    }

    private func save() {
        if runs.setExtraArguments(draft, for: configuration, of: project) { isPresented = false }
    }
}
