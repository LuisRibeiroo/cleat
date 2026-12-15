import SwiftUI

struct MenuFooterView: View {
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        VStack(spacing: 0) {
            row("Settings…", systemImage: "slider.horizontal.3") {
                openSettings()
                NSApp.activate()
                PopoverWindow.dismiss()
            }
            row("Quit Cleat", systemImage: "power", role: .destructive) {
                NSApp.terminate(nil)
            }
        }
        .padding(Spacing.small)
    }

    private func row(
        _ title: String, systemImage: String, role: ButtonRole? = nil, action: @escaping () -> Void
    ) -> some View {
        Button(role: role, action: action) {
            Label(title, systemImage: systemImage)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Spacing.small + 2)
                .padding(.vertical, Spacing.small - 1)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
