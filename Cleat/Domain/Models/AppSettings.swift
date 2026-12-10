/// Everything the user configures. Saved values are authoritative (ADR-0004).
struct AppSettings: Codable, Equatable, Sendable {
    var toolPaths: [ToolKind: String] = [:]

    func path(_ kind: ToolKind) -> String? {
        guard let path = toolPaths[kind]?.trimmed, !path.isEmpty else { return nil }
        return path
    }
}
