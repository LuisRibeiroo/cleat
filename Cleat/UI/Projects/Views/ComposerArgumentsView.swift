import SwiftUI

/// The Extra Arguments of the composed Run Configuration, saved as typed.
struct ComposerArgumentsView: View {
    let project: Project
    let configuration: RunConfiguration
    let model: RunComposerViewModel

    private var text: Binding<String> {
        Binding(
            get: { model.argumentsText(configuration, of: project) },
            set: { model.setArguments($0, for: configuration, of: project) })
    }

    var body: some View {
        ComposerStepView(title: "Extra Arguments") {
            TextField("Extra Arguments", text: text, prompt: Text("e.g. --verbose"))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .monospaced()
                // Each configuration has its own text: a new field, not the old one refilled.
                .id(configuration.id)
            if let problem = model.argumentsProblem(configuration, of: project) {
                Label(problem, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).foregroundStyle(StateStyle.failed)
            }
        }
    }
}
