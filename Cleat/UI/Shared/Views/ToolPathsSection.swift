import SwiftUI

struct ToolPathsSection: View {
    let model: ToolPathsViewModel

    var body: some View {
        PaneSectionView(title: "Tool Paths") {
            ForEach(ToolKind.allCases) { kind in
                ToolPathRowView(kind: kind, model: model)
            }
        }
        if let error = model.saveError {
            Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(StateStyle.failed)
        }
    }
}
