import Foundation

/// What a Project's `.vscode` folder says.
struct EditorConfig {
    var root: String
    /// Where a file comes from when `root` has none. The editor's files are often not versioned, so
    /// a worktree lacks them; the folder the user added is where they are.
    var fallback: String?

    init(root: String, fallback: String? = nil) {
        self.root = root
        self.fallback = fallback == root ? nil : fallback
    }

    /// The editor files of a Project, from its checkout and, failing that, the folder added.
    init(project: Project) {
        self.init(root: project.root, fallback: project.isLinkedCheckout ? project.path : nil)
    }

    var launch: [String: Any]? { JSONC.dictionary(atPath: path(of: "launch.json")) }
    var tasks: [String: Any]? { JSONC.dictionary(atPath: path(of: "tasks.json")) }
    private var settings: [String: Any]? { JSONC.dictionary(atPath: path(of: "settings.json")) }

    var presentFiles: [String] {
        ["launch.json", "tasks.json", "settings.json"].filter {
            FileManager.default.fileExists(atPath: path(of: $0))
        }
    }

    private func path(of file: String) -> String {
        let own = "\(root)/.vscode/\(file)"
        guard let fallback, !FileManager.default.fileExists(atPath: own) else { return own }
        return "\(fallback)/.vscode/\(file)"
    }

    /// `dart.flutterSdkPath`, absolute.
    var flutterSDKPath: String? {
        guard let value = (settings?["dart.flutterSdkPath"] as? String)?.trimmed, !value.isEmpty else { return nil }
        let expanded = (value as NSString).expandingTildeInPath
        return expanded.hasPrefix("/") ? expanded : (root as NSString).appendingPathComponent(expanded)
    }

    /// `dart.flutterRunAdditionalArgs`.
    var flutterRunArguments: [String] {
        settings?["dart.flutterRunAdditionalArgs"] as? [String] ?? []
    }

    var flutterTool: Tool {
        flutterSDKPath.map { .projectFlutter(sdk: $0) } ?? .flutter
    }
}
