import Foundation

/// What a Project's `.vscode` folder says.
struct EditorConfig {
    var root: String

    var launch: [String: Any]? { JSONC.dictionary(atPath: "\(root)/.vscode/launch.json") }
    var tasks: [String: Any]? { JSONC.dictionary(atPath: "\(root)/.vscode/tasks.json") }
    private var settings: [String: Any]? { JSONC.dictionary(atPath: "\(root)/.vscode/settings.json") }

    var presentFiles: [String] {
        ["launch.json", "tasks.json", "settings.json"].filter {
            FileManager.default.fileExists(atPath: "\(root)/.vscode/\($0)")
        }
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
