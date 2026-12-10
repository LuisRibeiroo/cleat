import SwiftUI

struct OnboardingView: View {
    let model: ToolPathsViewModel

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    Text("Check where your developer tools are. Cleat only uses the paths you save, and you can change them in Settings.")
                        .foregroundStyle(.secondary)
                }
                ToolPathsSection(model: model)
            }
            .formStyle(.grouped)
            Divider()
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
        .task { await model.load() }
        .navigationTitle("Welcome to Cleat")
    }
}
