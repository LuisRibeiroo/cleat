import SwiftUI

struct MenuRecordingsSection: View {
    let model: MenuViewModel

    var body: some View {
        if !model.recordings.isEmpty {
            Section("Recordings") {
                ForEach(model.recordings) { recording in
                    Button("Stop Recording \(recording.device.name)", systemImage: "record.circle") {
                        Task { await model.stopRecording(recording) }
                    }
                    .disabled(recording.isSaving)
                }
            }
        }
    }
}
