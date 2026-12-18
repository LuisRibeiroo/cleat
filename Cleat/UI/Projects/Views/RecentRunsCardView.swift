import SwiftUI

/// The Run Configurations started last, one click from running again on the same Device.
struct RecentRunsCardView: View {
    let project: Project
    let model: RunComposerViewModel

    var body: some View {
        let recents = model.recents(of: project)
        if !recents.isEmpty {
            ProjectCardView(title: "Run again with one click") {
                FlowLayout {
                    ForEach(recents) { recent in
                        Button(recent.configuration.name, systemImage: recent.configuration.startSymbol) {
                            Task { await model.runAgain(recent, of: project) }
                        }
                        .help(recent.deviceName.map { "\(recent.configuration.startTitle) on \($0)" } ?? recent.configuration.startTitle)
                    }
                }
            }
        }
    }
}
