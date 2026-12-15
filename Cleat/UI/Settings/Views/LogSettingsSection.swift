import SwiftUI

struct LogSettingsSection: View {
    @Bindable var model: PreferencesViewModel

    var body: some View {
        PaneSectionView(title: "Logs") {
            PaneRowView(title: "Memory cap per Log Stream") {
                HStack {
                    TextField("Megabytes", value: $model.bufferMegabytes, format: .number)
                        .labelsHidden()
                        .multilineTextAlignment(.trailing)
                        .frame(width: LayoutSize.numberFieldWidth)
                    Text("MB")
                }
            }
            PaneRowView(title: "Log Files folder") {
                HStack {
                    Text(model.logFolder).font(.caption).monospaced().textSelection(.enabled)
                    Button("Choose…") {
                        guard let path = FilePickerService.pick(folder: true, startingAt: model.logFolder)
                        else { return }
                        model.logFolder = path
                    }
                }
            }
            PaneRowView(title: "Delete Log Files after") {
                HStack {
                    TextField("Days", value: $model.logRetentionDays, format: .number)
                        .labelsHidden()
                        .multilineTextAlignment(.trailing)
                        .frame(width: LayoutSize.numberFieldWidth)
                    Text("days")
                }
            }
            if let error = model.saveError {
                Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(StateStyle.failed)
            }
        }
    }
}
