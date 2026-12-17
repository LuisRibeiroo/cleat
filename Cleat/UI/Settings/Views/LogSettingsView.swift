import SwiftUI

struct LogSettingsView: View {
    let model: PreferencesViewModel

    var body: some View {
        PaneScrollView {
            LogMemoryCardView(model: model)
            LogFilesCardView(model: model)
            SettingsProblemView(message: model.saveError ?? model.folderError)
        }
    }
}
