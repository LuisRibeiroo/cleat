import SwiftUI

/// A Project's app icon, or a dashed placeholder when none was found.
struct AppIconTileView: View {
    let image: NSImage?
    var size: CGFloat = LayoutSize.projectIcon

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: "shippingbox")
                    .font(.system(size: size * 0.42))
                    .foregroundStyle(.tertiary)
                    .frame(width: size, height: size)
                    .background(.quaternary.opacity(0.5))
                    .overlay(shape.stroke(.tertiary, style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
            }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .accessibilityHidden(true)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: size * Radius.appIconRatio)
    }
}
