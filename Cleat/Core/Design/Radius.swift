import CoreGraphics

enum Radius {
    static let control: CGFloat = 8
    static let card: CGFloat = 12
    static let popover: CGFloat = 16
    /// Share of a tile's side, for the rounded square of an app icon.
    static let appIconRatio: CGFloat = 0.225
    /// Share of a tile's side, for the platform tiles.
    static let platformTileRatio: CGFloat = 0.28
}
