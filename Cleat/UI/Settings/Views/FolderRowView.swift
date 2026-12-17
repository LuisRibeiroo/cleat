import SwiftUI

/// A folder setting: where it is, a way to open it and a way to change it.
struct FolderRowView: View {
    let title: LocalizedStringKey
    @Binding var path: String
    let model: PreferencesViewModel

    var body: some View {
        HStack(spacing: Spacing.small) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(path)
                    .font(.caption).monospaced().foregroundStyle(.secondary)
                    .lineLimit(1).truncationMode(.middle).help(path).textSelection(.enabled)
            }
            Spacer(minLength: Spacing.small)
            Button("Show in Finder") { model.showInFinder(path) }
            Button("Choose…") {
                guard let chosen = FilePickerService.pick(folder: true, startingAt: path) else { return }
                path = chosen
            }
        }
    }
}
