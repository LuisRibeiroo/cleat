import SwiftUI

/// The values of one axis: large cards for the mode, chips for the others.
struct ComposerAxisView: View {
    let axis: RunComposer.Axis
    let choices: RunComposer
    let pick: (String) -> Void

    var body: some View {
        if axis == .mode {
            HStack(spacing: Spacing.small) {
                ForEach(choices.values(axis), id: \.self) { mode in
                    ChoiceCardView(
                        title: mode, note: choices.note(ofMode: mode), symbol: choices.symbol(ofMode: mode),
                        fill: Palette.field, isSelected: choices.value(axis) == mode
                    ) { pick(mode) }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        } else {
            FlowLayout {
                ForEach(choices.values(axis), id: \.self) { value in
                    ComposerChipView(title: choices.title(of: value, on: axis), isSelected: choices.value(axis) == value) {
                        pick(value)
                    }
                }
            }
        }
    }
}
