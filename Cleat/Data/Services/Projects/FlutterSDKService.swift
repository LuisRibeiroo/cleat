import Foundation

struct FlutterSDK: Equatable, Sendable {
    var root: String
    var version: String
}

/// Asks Flutter which SDK it resolves to inside a Project folder (US-018).
@MainActor
struct FlutterSDKService {
    let tools: any ToolInvoking

    func sdk(for project: Project) async -> Result<FlutterSDK, ToolError> {
        let tool = EditorConfig(project: project).flutterTool
        let result = await tools.run(tool, ["--version", "--machine"], in: project.root, timeout: .seconds(120))
        return result.flatMap { output in
            Result { () throws(ToolError) in try Self.parse(output.text) }
        }
    }

    /// Flutter may print notices around the JSON object.
    static func parse(_ text: String) throws(ToolError) -> FlutterSDK {
        guard let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}"), start < end,
              let object = JSONC.object(from: String(text[start...end])) as? [String: Any],
              let root = object["flutterRoot"] as? String,
              let version = (object["flutterVersion"] ?? object["frameworkVersion"]) as? String
        else { throw .unreadableOutput("flutter --version") }
        return FlutterSDK(root: root, version: version)
    }
}
