import SwiftUI

/// Mode, flavor and Device picked one after the other, then one Run button.
struct RunComposerView: View {
    let project: Project
    let choices: RunComposer
    let model: RunComposerViewModel

    var body: some View {
        ProjectCardView {
            VStack(alignment: .leading, spacing: Spacing.large - 4) {
                ForEach(Array(choices.steps.enumerated()), id: \.element) { index, axis in
                    ComposerStepView(title: "\(index + 1) · \(choices.title(of: axis))") {
                        ComposerAxisView(axis: axis, choices: choices) { value in
                            model.select(choices.picking(value, on: axis), in: project)
                        }
                    }
                }
                ComposerStepView(title: "\(choices.steps.count + 1) · Device") {
                    ComposerDeviceView(project: project, configuration: choices.selected, model: model)
                }
                ComposerArgumentsView(project: project, configuration: choices.selected, model: model)
                ComposerRunBarView(project: project, configuration: choices.selected, model: model)
            }
        }
    }
}
