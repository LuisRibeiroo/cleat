import Foundation

/// Everything the user configures. Saved values are authoritative (ADR-0004).
struct AppSettings: Codable, Equatable, Sendable {
    static let logBufferRange = 1...1024
    static let defaultLogBufferMegabytes = 50

    var toolPaths: [ToolKind: String] = [:]
    /// The cap of each Log Buffer.
    var logBufferMegabytes = defaultLogBufferMegabytes
    /// Where screenshots and recordings go.
    var captureFolder = defaultCaptureFolder

    static var defaultCaptureFolder: String {
        FileManager.default.homeDirectoryForCurrentUser.appending(path: "Desktop").path
    }

    init(toolPaths: [ToolKind: String] = [:]) {
        self.toolPaths = toolPaths
    }

    /// Settings saved by an earlier version miss the newer keys.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        toolPaths = try values.decodeIfPresent([ToolKind: String].self, forKey: .toolPaths) ?? [:]
        logBufferMegabytes = try values.decodeIfPresent(Int.self, forKey: .logBufferMegabytes)
            ?? Self.defaultLogBufferMegabytes
        captureFolder = try values.decodeIfPresent(String.self, forKey: .captureFolder) ?? Self.defaultCaptureFolder
    }

    func path(_ kind: ToolKind) -> String? {
        guard let path = toolPaths[kind]?.trimmed, !path.isEmpty else { return nil }
        return path
    }
}
