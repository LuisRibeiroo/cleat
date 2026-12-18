import SwiftUI

/// What is about to run, in words and as a command, and the button that does it.
struct ComposerRunBarView: View {
    let project: Project
    let configuration: RunConfiguration
    let model: RunComposerViewModel

    var body: some View {
        HStack(spacing: Spacing.medium) {
            VStack(alignment: .leading, spacing: 2) {
                Text(headline).fontWeight(.semibold).lineLimit(1)
                Text(command)
                    .font(.caption).monospaced().foregroundStyle(.secondary)
                    .lineLimit(2).truncationMode(.middle).textSelection(.enabled).help(command)
            }
            Spacer(minLength: Spacing.small)
            buttons.controlSize(.large)
        }
    }

    private var headline: String {
        let device = model.device(for: configuration, of: project)
        return [configuration.name, device.map { "on \($0.name)" }].compactMap { $0 }.joined(separator: " ")
    }

    private var command: String {
        configuration.commandPreview(extraArguments: model.runs.extraArguments(for: configuration, of: project))
    }

    @ViewBuilder
    private var buttons: some View {
        if model.runToRestart(configuration, of: project) != nil {
            // The app takes one attach at a time.
            if !configuration.attaches {
                Button("Start New Run", systemImage: RunSymbol.runAnother) { run(asNew: true) }
                    .help("Start another Run alongside")
            }
            Button(configuration.restartTitle, systemImage: RunSymbol.restart) { run(asNew: false) }
                .buttonStyle(.hoverProminent)
        } else {
            Button(configuration.startTitle, systemImage: configuration.startSymbol) { run(asNew: false) }
                .buttonStyle(.hoverProminent)
                .disabled(!model.canRun(configuration, of: project))
        }
    }

    private func run(asNew: Bool) {
        Task { await model.run(configuration, of: project, asNew: asNew) }
    }
}
