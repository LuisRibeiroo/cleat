/// The app icon as an image: sand in Light, petrol in Dark.
enum AppIconAsset {
    static func name(isDark: Bool) -> String {
        isDark ? "AppIconDark" : "AppIconLight"
    }
}
