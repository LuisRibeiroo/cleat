import Foundation

/// Finds the app icon a Project already has on disk, to show beside its name. It only reads:
/// the folder is the user's.
struct ProjectIconService: Sendable {
    /// Folders that hold copies of the app's files, not the app's own.
    private static let skippedFolders: Set<String> = ["Pods", "build", "DerivedData", "Carthage", "node_modules", ".build"]
    private static let androidFolders = [
        "mipmap-xxxhdpi", "mipmap-xxhdpi", "mipmap-xhdpi", "mipmap-hdpi", "mipmap-mdpi", "mipmap",
    ]
    private static let androidNames = ["ic_launcher.png", "ic_launcher.webp", "ic_launcher_round.png"]
    private static let webIcons = ["web/icons/Icon-512.png", "web/icons/Icon-192.png", "web/favicon.png"]

    /// The best icon: iOS first (a full square, up to 1024 px), then Android, then a Flutter web icon.
    func iconURL(for project: Project) -> URL? {
        if project.stacks.contains(.ios) || project.stacks.contains(.flutter),
           let url = iosIcon(in: project) { return url }
        if project.stacks.contains(.android) || project.stacks.contains(.flutter),
           let url = androidIcon(in: project) { return url }
        guard project.stacks.contains(.flutter) else { return nil }
        return Self.webIcons.map { URL(filePath: project.path).appending(path: $0) }
            .first { FileManager.default.fileExists(atPath: $0.path(percentEncoded: false)) }
    }

    // MARK: iOS

    private func iosIcon(in project: Project) -> URL? {
        let flutter = URL(filePath: project.path).appending(path: "ios/Runner/Assets.xcassets/AppIcon.appiconset")
        var sets = [flutter]
        if project.stacks.contains(.ios) { sets += appIconSets(under: project.path, maxDepth: 4) }
        return sets.lazy.compactMap(largestImage(inAppIconSet:)).first
    }

    private func appIconSets(under root: String, maxDepth: Int) -> [URL] {
        guard let walker = FileManager.default.enumerator(
            at: URL(filePath: root), includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles, .skipsPackageDescendants])
        else { return [] }
        var found: [URL] = []
        for case let url as URL in walker {
            if walker.level > maxDepth || Self.skippedFolders.contains(url.lastPathComponent) {
                walker.skipDescendants()
            } else if url.lastPathComponent == "AppIcon.appiconset" {
                found.append(url)
                walker.skipDescendants()
            }
        }
        return found.sorted { $0.path < $1.path }
    }

    /// The image with the most pixels in an `.appiconset`, read from its `Contents.json`.
    private func largestImage(inAppIconSet folder: URL) -> URL? {
        let data = try? Data(contentsOf: folder.appending(path: "Contents.json"))
        let images = (data.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any])?["images"]
            as? [[String: Any]] ?? []
        let sized = images.compactMap { image -> (URL, Double)? in
            guard let name = image["filename"] as? String else { return nil }
            let url = folder.appending(path: name)
            guard FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) else { return nil }
            return (url, Self.pixels(size: image["size"] as? String, scale: image["scale"] as? String))
        }
        return sized.max { $0.1 < $1.1 }?.0
    }

    private static func pixels(size: String?, scale: String?) -> Double {
        let side = size?.split(separator: "x").first.flatMap { Double($0) } ?? 0
        let factor = scale.flatMap { Double($0.dropLast()) } ?? 1
        return side * factor
    }

    // MARK: Android

    private func androidIcon(in project: Project) -> URL? {
        let root = URL(filePath: project.path)
        var resources = [root.appending(path: "android/app/src/main/res")]
        resources += project.androidModules.map {
            root.appending(path: $0.replacingOccurrences(of: ":", with: "/")).appending(path: "src/main/res")
        }
        for resource in resources {
            for folder in Self.androidFolders {
                for name in Self.androidNames {
                    let url = resource.appending(path: folder).appending(path: name)
                    if FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) { return url }
                }
            }
        }
        return nil
    }
}
