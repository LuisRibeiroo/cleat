import SwiftUI

/// Where Log Files go and for how long they are kept.
struct LogFilesCardView: View {
    @Bindable var model: PreferencesViewModel
    /// "Other" was picked, even while the number of days is still one of the presets.
    @State private var isCustom = false

    private static let presets = [1, 7, 30]
    private static let other = 0

    private var choice: Binding<Int> {
        Binding(
            get: { isCustom || !Self.presets.contains(model.logRetentionDays) ? Self.other : model.logRetentionDays },
            set: {
                isCustom = $0 == Self.other
                if !isCustom { model.logRetentionDays = $0 }
            })
    }

    var body: some View {
        PaneSectionView(title: "Log Files") {
            PaneRowView(title: "Delete after") {
                HStack {
                    Picker("Delete Log Files after", selection: choice) {
                        ForEach(Self.presets, id: \.self) { Text($0 == 1 ? "1 day" : "\($0) days").tag($0) }
                        Text("Other…").tag(Self.other)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                    if choice.wrappedValue == Self.other { customDays }
                }
            }
            FolderRowView(title: "Folder", path: $model.logFolder, model: model)
        }
    }

    private var customDays: some View {
        HStack(spacing: Spacing.tiny) {
            TextField("Days", value: $model.logRetentionDays, format: .number)
                .labelsHidden()
                .multilineTextAlignment(.trailing)
                .frame(width: LayoutSize.numberFieldWidth)
            Text("days")
        }
    }
}
