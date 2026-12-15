import SwiftUI

struct MenuHeaderView: View {
    let model: MenuViewModel
    let openCleat: () -> Void

    var body: some View {
        HStack(spacing: Spacing.medium) {
            Image("MenuBarIcon")
                .resizable().scaledToFit()
                .frame(width: 22)
                .foregroundStyle(Palette.onPetrol)
                .frame(width: 34, height: 34)
                .background(Palette.petrolRaised, in: RoundedRectangle(cornerRadius: Radius.control + 1))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text("Cleat").font(.headline).foregroundStyle(.white)
                Text(model.summary).font(.caption).foregroundStyle(Palette.onPetrolSecondary)
            }
            Spacer(minLength: Spacing.small)
            Button(action: openCleat) {
                Label("Open Cleat", systemImage: "arrow.up.right")
                    .labelStyle(.titleAndIcon)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .tint(.white)
            .foregroundStyle(.white)
        }
        .padding(.horizontal, Spacing.medium + Spacing.tiny)
        .padding(.vertical, Spacing.medium + 2)
        .background(Palette.petrol)
    }
}
