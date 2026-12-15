import SwiftUI

struct MenuRecordingsSection: View {
    let model: MenuViewModel

    var body: some View {
        if !model.recordings.isEmpty {
            MenuSectionLabelView(title: "Recordings")
            VStack(spacing: Spacing.small) {
                ForEach(model.recordings) { recording in
                    HStack(spacing: Spacing.medium - 2) {
                        Image(systemName: "record.circle").foregroundStyle(StateStyle.failed)
                            .accessibilityHidden(true)
                        Text(recording.device.name).fontWeight(.semibold).lineLimit(1)
                        Spacer()
                        Button("Stop Recording", systemImage: "stop.fill") {
                            Task { await model.stopRecording(recording) }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(recording.isSaving)
                    }
                    .padding(Spacing.medium)
                    .background(StateStyle.failed.opacity(0.07), in: RoundedRectangle(cornerRadius: Radius.card))
                    .overlay(RoundedRectangle(cornerRadius: Radius.card).stroke(StateStyle.failed.opacity(0.3)))
                    .padding(.horizontal, Spacing.medium)
                }
            }
        }
    }
}
