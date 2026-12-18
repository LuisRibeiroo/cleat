import SwiftUI

/// A Run that failed and was not looked at yet. The card itself opens its log.
struct MenuFailedRunCardView: View {
    let run: Run
    let model: MenuViewModel
    let openWindow: () -> Void

    var body: some View {
        MenuStateCardView(tone: .failed, title: "Failed", action: showLog) {
            if case let .failed(_, code?) = run.state { Text("exit \(code)") }
        } content: {
            Text(run.title).fontWeight(.bold).lineLimit(1)
            if let device = run.device { MenuRunDeviceView(device: device) }
            HStack(spacing: Spacing.small - 2) {
                Button("Show Log", systemImage: "text.alignleft", action: showLog)
                Button("Dismiss", systemImage: "xmark") { run.dismiss() }
            }
            .buttonStyle(.hoverBordered)
            .controlSize(.small)
        }
    }

    private func showLog() {
        model.showLog(of: run)
        openWindow()
    }
}
