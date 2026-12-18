import SwiftUI

/// Offers to stop what a previous session left running (US-028).
struct LeftoverRunsBanner: View {
    let model: RunsViewModel

    var body: some View {
        Group { banner }.motion(Motion.list, value: model.leftovers.isEmpty)
    }

    @ViewBuilder
    private var banner: some View {
        if !model.leftovers.isEmpty {
            HStack(spacing: Spacing.medium) {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(StateStyle.pending)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Still running from a previous session")
                    Text(summary).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer()
                Button("Stop Them") { Task { await model.stopLeftovers() } }
                Button("Ignore") { model.ignoreLeftovers() }
            }
            .buttonStyle(.hoverAutomatic)
            .padding(Spacing.medium)
            .background(.quaternary)
            .transition(Motion.banner)
        }
    }

    private var summary: String {
        model.leftovers.map { "\($0.name) (PID \($0.pid))" }.joined(separator: ", ")
    }
}
