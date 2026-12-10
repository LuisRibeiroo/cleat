import SwiftUI

struct ToolPathsSection: View {
    let model: ToolPathsViewModel

    var body: some View {
        Section("Tool Paths") {
            ForEach(ToolKind.allCases) { kind in
                ToolPathRowView(kind: kind, model: model)
            }
        }
        if let error = model.saveError {
            Section {
                Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(StateStyle.failed)
            }
        }
    }
}
