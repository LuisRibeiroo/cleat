import SwiftUI

/// The "more" menu of a Run Configuration or of its Run: its Extra Arguments.
struct ExtraArgumentsMenuView: View {
    let project: Project
    let configuration: RunConfiguration
    let runs: RunsViewModel
    @State private var isEditing = false

    var body: some View {
        Menu("More", systemImage: "ellipsis.circle") {
            Button("Extra Arguments…", systemImage: "text.append") { isEditing = true }
            if !runs.extraArguments(for: configuration, of: project).isEmpty {
                Button("Clear Extra Arguments", systemImage: "xmark") {
                    runs.setExtraArguments("", for: configuration, of: project)
                }
            }
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .labelStyle(.iconOnly)
        .fixedSize()
        .help("Extra Arguments")
        .popover(isPresented: $isEditing) {
            ExtraArgumentsEditorView(
                project: project, configuration: configuration, runs: runs, isPresented: $isEditing)
        }
    }
}
