import SwiftUI

/// A theme shown as a small window in its colors; System shows both.
struct ThemeCardView: View {
    let preference: AppearancePreference
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: Spacing.small) {
                preview
                Text(preference.title).font(.callout.weight(isSelected ? .semibold : .regular))
            }
        }
        .buttonStyle(.hoverPlain(in: RoundedRectangle(cornerRadius: Radius.card)))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var schemes: [ColorScheme] {
        switch preference {
        case .system: [.light, .dark]
        case .light: [.light]
        case .dark: [.dark]
        }
    }

    private var preview: some View {
        HStack(spacing: 0) {
            Palette.petrol.frame(width: LayoutSize.themePreviewWidth / 4)
            ForEach(schemes, id: \.self) { scheme in
                lines.environment(\.colorScheme, scheme)
            }
        }
        .frame(width: LayoutSize.themePreviewWidth, height: LayoutSize.themePreviewHeight)
        .clipShape(RoundedRectangle(cornerRadius: Radius.control))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.control)
                .stroke(isSelected ? Palette.accent : Palette.line, lineWidth: isSelected ? 2 : 1))
    }

    private var lines: some View {
        VStack(alignment: .leading, spacing: Spacing.tiny) {
            ForEach(0..<3, id: \.self) { _ in
                Capsule().fill(Palette.line).frame(height: Spacing.tiny + 2)
            }
        }
        .padding(Spacing.small)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Palette.sand)
    }
}
