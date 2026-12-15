import SwiftUI

/// A Run that failed and was not looked at yet.
struct MenuFailedRunCardView: View {
    let run: Run
    let model: MenuViewModel
    let openWindow: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            HStack(spacing: Spacing.small) {
                Image(systemName: run.state.symbol).foregroundStyle(run.state.style).accessibilityHidden(true)
                Text(run.title).fontWeight(.semibold).lineLimit(1)
            }
            Text(run.state.title).font(.caption).foregroundStyle(.secondary)
            HStack(spacing: Spacing.small - 2) {
                Button("Show Log", systemImage: "text.alignleft") {
                    model.showLog(of: run)
                    openWindow()
                }
                Button("Dismiss", systemImage: "xmark") { run.markSeen() }
                    .buttonStyle(.borderless)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(Spacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.paper, in: RoundedRectangle(cornerRadius: Radius.card))
        .overlay(RoundedRectangle(cornerRadius: Radius.card).stroke(StateStyle.failed.opacity(0.55)))
        .padding(.horizontal, Spacing.medium)
    }
}
