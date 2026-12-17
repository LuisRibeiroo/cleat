import SwiftUI

struct CaptureSettingsView: View {
    @Bindable var model: PreferencesViewModel

    var body: some View {
        PaneScrollView {
            PaneSectionView(title: "Screenshots and recordings") {
                FolderRowView(title: "Save to", path: $model.captureFolder, model: model)
            }
            SettingsProblemView(message: model.saveError ?? model.folderError)
        }
    }
}
