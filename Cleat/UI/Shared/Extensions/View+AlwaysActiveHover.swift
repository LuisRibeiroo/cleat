import SwiftUI

extension View {
    /// Like `onHover`, but it also reports while the app is not active.
    func onAlwaysActiveHover(_ action: @escaping (Bool) -> Void) -> some View {
        background(AlwaysActiveHoverView(onChange: action))
    }
}
