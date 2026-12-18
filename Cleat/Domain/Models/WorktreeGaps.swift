import Foundation

/// Files git leaves out of a worktree and a build still needs: secrets and local settings kept
/// out of the repository. A new worktree starts without them.
enum WorktreeGaps {
    /// Where they usually are, from the root of a Project.
    static let watched = [
        ".env", ".env.local", "local.properties", "keystore.properties", "google-services.json",
        "app/google-services.json", "GoogleService-Info.plist", "android/local.properties",
        "android/key.properties", "android/app/google-services.json", "ios/Runner/GoogleService-Info.plist",
        "lib/firebase_options.dart",
    ]

    /// Those that `source` has and `root` has not.
    static func missing(
        in root: String, from source: String,
        exists: (String) -> Bool = { FileManager.default.fileExists(atPath: $0) }
    ) -> [String] {
        guard Worktree.normalized(root) != Worktree.normalized(source) else { return [] }
        return watched.filter { exists("\(source)/\($0)") && !exists("\(root)/\($0)") }
    }
}
