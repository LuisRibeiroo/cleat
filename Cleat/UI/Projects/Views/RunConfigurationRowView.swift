import SwiftUI

struct RunConfigurationRowView: View {
    let project: Project
    let configuration: RunConfiguration
    let runs: RunsViewModel

    var body: some View {
        HStack {
            if configuration.unavailableReason != nil {
                Image(systemName: "nosign").foregroundStyle(.secondary).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(configuration.name)
                    .foregroundStyle(configuration.unavailableReason == nil ? .primary : .secondary)
                if let reason = configuration.unavailableReason {
                    Text("Not runnable: \(reason)").font(.caption).foregroundStyle(.secondary)
                }
                if !extraArguments.isEmpty {
                    Text("+ \(extraArguments)")
                        .font(.caption).monospaced().foregroundStyle(.secondary).lineLimit(1)
                        .truncationMode(.middle).help("Extra Arguments: \(extraArguments)")
                }
            }
            Spacer()
            if configuration.unavailableReason == nil {
                buttons.buttonStyle(.borderless).labelStyle(.iconOnly)
                if configuration.extraArgumentsTarget != nil {
                    ExtraArgumentsMenuView(project: project, configuration: configuration, runs: runs)
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var extraArguments: String {
        runs.extraArguments(for: configuration, of: project)
    }

    @ViewBuilder
    private var buttons: some View {
        if runs.activeRun(configuration, of: project) != nil {
            Button("Start New Run", systemImage: RunSymbol.runAnother) {
                Task { await runs.startAnother(configuration, of: project) }
            }
            .help("Start another Run alongside")
            Button("Restart \(configuration.name)", systemImage: configuration.restartSymbol) { play() }
                .help("Restart")
        } else {
            Button("Run \(configuration.name)", systemImage: RunSymbol.run) { play() }
                .help("Run")
        }
    }

    private func play() {
        Task { await runs.play(configuration, of: project) }
    }
}
