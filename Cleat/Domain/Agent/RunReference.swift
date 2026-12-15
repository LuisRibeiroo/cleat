import Foundation

/// Finds the Run a command names: its id, the start of its id, or `latest`.
enum RunReference {
    struct Entry: Equatable {
        var id: UUID
        var startedAt: Date
    }

    static let minimumPrefix = 4

    static func resolve(_ entries: [Entry], query: String?) -> Result<UUID, AgentError> {
        let wanted = (query ?? "latest").trimmingCharacters(in: .whitespaces).lowercased()
        guard !entries.isEmpty else {
            return .failure(AgentError(code: .usage, message: "There is no Run in this session.", next: "cleat run"))
        }
        if wanted == "latest" || wanted.isEmpty {
            return .success(entries.max { $0.startedAt < $1.startedAt }!.id)
        }
        let found = wanted.count >= minimumPrefix ? entries.filter { $0.id.uuidString.lowercased().hasPrefix(wanted) } : []
        if found.count == 1, let only = found.first { return .success(only.id) }
        let reason = found.isEmpty ? "No Run matches “\(wanted)”." : "“\(wanted)” matches more than one Run: use more of its id."
        return .failure(.usage("\(reason) Use the id from `cleat runs`, or `latest`.", next: "cleat runs"))
    }
}
