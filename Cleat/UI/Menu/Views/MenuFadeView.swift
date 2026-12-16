import SwiftUI

/// The bottom of a list that goes on.
struct MenuFadeView: View {
    var body: some View {
        LinearGradient(colors: [Palette.sand.opacity(0), Palette.sand], startPoint: .top, endPoint: .bottom)
            .frame(height: LayoutSize.menuFadeHeight)
            .allowsHitTesting(false)
    }
}
