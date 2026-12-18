import SwiftUI

/// The Virtual Devices that can be booted, folded until asked for.
struct MenuBootSection: View {
    let model: MenuViewModel
    let openCleat: () -> Void
    @State private var isExpanded: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(model: MenuViewModel, openCleat: @escaping () -> Void, startsExpanded: Bool = false) {
        self.model = model
        self.openCleat = openCleat
        _isExpanded = State(initialValue: startsExpanded)
    }

    var body: some View {
        VStack(spacing: 0) {
            MenuBootRowView(count: model.bootableDevices.count, isExpanded: isExpanded) {
                withAnimation(Motion.resolve(Motion.expand, reduced: reduceMotion)) { isExpanded.toggle() }
            }
            if isExpanded {
                VStack(spacing: 0) {
                    ForEach(model.bootableDevices) { device in
                        MenuDeviceRowView(
                            device: device, model: model, openCleat: openCleat, inset: Spacing.tiny)
                    }
                }
                .padding(.vertical, Spacing.tiny - 2)
                .nauticalCard()
                .padding(.horizontal, Spacing.medium)
                .padding(.bottom, Spacing.tiny - 2)
                .transition(.opacity)
            }
        }
        // The list is revealed from under its row as the popover grows.
        .clipped()
    }
}
