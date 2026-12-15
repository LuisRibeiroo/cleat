import SwiftUI

/// One past Log File: when it was written and how big it is.
struct LogFileRowView: View {
    let file: LogFile
    let reveal: () -> Void

    var body: some View {
        HStack(spacing: Spacing.small) {
            Image(systemName: "doc.text").foregroundStyle(.secondary).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(file.modifiedAt, format: .dateTime.day().month().hour().minute())
                Text(Int64(file.size), format: .byteCount(style: .file))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .contextMenu {
            Button("Reveal in Finder", action: reveal)
        }
    }
}
