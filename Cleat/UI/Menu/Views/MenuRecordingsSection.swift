import SwiftUI

struct MenuRecordingsSection: View {
    let model: MenuViewModel

    var body: some View {
        if !model.recordings.isEmpty {
            MenuSectionLabelView(title: "Recordings")
            VStack(spacing: Spacing.small) {
                ForEach(model.recordings) { recording in
                    MenuRecordingRowView(recording: recording, model: model)
                }
            }
        }
    }
}
