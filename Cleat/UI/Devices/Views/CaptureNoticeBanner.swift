import SwiftUI

/// What the last capture did.
struct CaptureNoticeBanner: View {
    let model: DeviceToolsViewModel

    var body: some View {
        Group { banner }.motion(Motion.list, value: model.notice == nil)
    }

    @ViewBuilder
    private var banner: some View {
        if let notice = model.notice {
            HStack(spacing: Spacing.medium) {
                Image(systemName: notice.file == nil ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    .foregroundStyle(notice.file == nil ? StateStyle.pending : StateStyle.active)
                    .accessibilityLabel(notice.file == nil ? "Failed" : "Done")
                Text(notice.text).lineLimit(3).textSelection(.enabled)
                Spacer()
                if let file = notice.file {
                    Button("Reveal in Finder") { model.reveal(file) }
                }
                Button("Dismiss", systemImage: "xmark") { model.notice = nil }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.hoverBorderless)
                    .help("Dismiss")
            }
            .padding(Spacing.medium)
            .background(.quaternary)
            .transition(Motion.banner)
        }
    }
}
