import SwiftUI

struct OnboardingView: View {
    let model: ToolPathsViewModel

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.large) {
                    PaneHeaderView(
                        title: "Welcome to Cleat",
                        subtitle: "Check where your developer tools are. Cleat only uses the paths you save, and you can change them in Settings.")
                    ToolPathsSection(model: model)
                }
                .padding(Spacing.large + Spacing.small)
            }
            Divider().overlay(Palette.line)
            HStack {
                if model.isDetecting {
                    ProgressView().controlSize(.small)
                    Text("Looking for tools…").foregroundStyle(.secondary)
                }
                Spacer()
                Button("Continue") { model.finishOnboarding() }
                    .buttonStyle(.borderedProminent)
                    .disabled(model.isDetecting)
            }
            .padding(Spacing.medium)
        }
        .nauticalSurface()
        .task { await model.load() }
        .navigationTitle("Welcome to Cleat")
    }
}
