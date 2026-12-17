import SwiftUI

/// The header for a Run: the app, how it was started and where, its state and how long it has
/// been up, or was before it ended.
struct QuickMenuRunHeaderView: View {
    let run: Run
    var icon: NSImage?
    var topPadding: CGFloat = Spacing.medium + 2

    var body: some View {
        HStack(spacing: Spacing.medium - 2) {
            QuickMenuIconView(image: icon)
            VStack(alignment: .leading, spacing: 1) {
                Text(run.project.name).font(.headline).foregroundStyle(.white).lineLimit(1)
                Text("\(run.configuration.name) · \(run.device?.name ?? "No Device")")
                    .font(.caption).foregroundStyle(Palette.onPetrolSecondary).lineLimit(1)
            }
            Spacer(minLength: Spacing.small)
            VStack(alignment: .trailing, spacing: 1) {
                HStack(spacing: Spacing.tiny + 1) {
                    Circle().fill(run.state.style).frame(width: 8, height: 8).accessibilityHidden(true)
                    Text(run.state.title).font(.caption.weight(.semibold)).foregroundStyle(.white)
                }
                TimelineView(.periodic(from: run.startedAt, by: 1)) { context in
                    Text(run.startedAt.elapsedText(now: run.endedAt ?? context.date))
                        .font(.caption.monospacedDigit()).foregroundStyle(Palette.onPetrolSecondary)
                }
            }
        }
        .padding(.horizontal, Spacing.medium + Spacing.tiny)
        .padding(.top, topPadding)
        .padding(.bottom, Spacing.medium + 2)
        .background(Palette.petrol)
        .accessibilityElement(children: .combine)
    }
}
