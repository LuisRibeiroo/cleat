import SwiftUI

struct LogSettingsSection: View {
    @Bindable var model: LogSettingsViewModel

    var body: some View {
        Section("Logs") {
            LabeledContent("Memory cap per Log Stream") {
                HStack {
                    TextField("Megabytes", value: $model.bufferMegabytes, format: .number)
                        .labelsHidden()
                        .multilineTextAlignment(.trailing)
                        .frame(width: LayoutSize.numberFieldWidth)
                    Text("MB")
                }
            }
            if let error = model.saveError {
                Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red)
            }
        }
    }
}
