import Foundation
import Observation

/// The last URLs opened, per Project or globally (FR-9).
@MainActor
@Observable
final class DeepLinkRepository {
    static let limit = 20
    private static let global = "global"

    private var history: [String: [String]]
    private let store: JSONStore<[String: [String]]>

    init(directory: URL) {
        store = JSONStore(directory: directory, name: "deep-links")
        history = (try? store.load()) ?? [:]
    }

    func urls(for project: Project.ID?) -> [String] {
        history[key(project)] ?? []
    }

    func add(_ url: String, for project: Project.ID?) {
        var urls = urls(for: project).filter { $0 != url }
        urls.insert(url, at: 0)
        history[key(project)] = Array(urls.prefix(Self.limit))
        // Losing the history only loses a shortcut.
        try? store.save(history)
    }

    private func key(_ project: Project.ID?) -> String {
        project?.uuidString ?? Self.global
    }
}
