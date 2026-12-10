import SwiftUI

struct CaptureSettingsSection: View {
    let model: PreferencesViewModel

    var body: some View {
        Section("Screenshots and recordings") {
            LabeledContent("Save to") {
                HStack {
                    Text(model.captureFolder).font(.caption).monospaced().textSelection(.enabled)
                    Button("Choose…") {
                        guard let path = FilePickerService.pick(folder: true, startingAt: model.captureFolder)
                        else { return }
                        model.captureFolder = path
                    }
                }
            }
        }
    }
}
