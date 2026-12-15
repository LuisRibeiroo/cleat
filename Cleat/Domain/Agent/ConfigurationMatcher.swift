import Foundation

/// Finds the Run Configuration a `--config` option names. With none named and one that can run,
/// that one is the default.
enum ConfigurationMatcher {
    static func resolve(_ configurations: [RunConfiguration], query: String?) -> Result<RunConfiguration, AgentError> {
        if let query { return byQuery(configurations, query: query) }
        let runnable = configurations.filter { $0.unavailableReason == nil }
        if runnable.count == 1, let only = runnable.first { return .success(only) }
        let reason = runnable.isEmpty ? "This Project has no Run Configuration that can run." : "Several Run Configurations can run: pass --config."
        return .failure(.usage("\(reason) \(list(configurations))", next: "cleat configs"))
    }

    private static func byQuery(_ configurations: [RunConfiguration], query: String) -> Result<RunConfiguration, AgentError> {
        let wanted = query.trimmingCharacters(in: .whitespaces)
        let match = configurations.first { $0.id == wanted }
            ?? unique(configurations.filter { $0.name.caseInsensitiveCompare(wanted) == .orderedSame })
            ?? unique(configurations.filter { $0.name.localizedCaseInsensitiveContains(wanted) })
        guard let match else {
            return .failure(.usage("No Run Configuration matches “\(wanted)”, or more than one does. \(list(configurations))", next: "cleat configs"))
        }
        if let reason = match.unavailableReason {
            return .failure(AgentError(code: .unsupported, message: "“\(match.name)” cannot run: \(reason)", next: "cleat configs"))
        }
        return .success(match)
    }

    private static func unique(_ found: [RunConfiguration]) -> RunConfiguration? {
        found.count == 1 ? found.first : nil
    }

    private static func list(_ configurations: [RunConfiguration]) -> String {
        configurations.isEmpty ? "None is listed." : "Run Configurations: " + configurations.map(\.name).joined(separator: ", ") + "."
    }
}
