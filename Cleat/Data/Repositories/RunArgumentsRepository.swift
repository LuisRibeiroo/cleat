import Foundation
import Observation
import OSLog

/// The Extra Arguments of each Run Configuration (see CONTEXT.md).
@MainActor
@Observable
final class RunArgumentsRepository {
    private var values: [String: String] = [:]
    @ObservationIgnored private let store: JSONStore<[String: String]>

    init(directory: URL) {
        store = JSONStore(directory: directory, name: "run-arguments")
        do {
            values = try store.load() ?? [:]
        } catch {
            Logger(subsystem: "io.luisribeiroo.cleat", category: "runs").error("\(error.message)")
        }
    }

    func arguments(for configuration: RunConfiguration, of project: Project) -> String {
        values[configuration.memoryKey(in: project)] ?? ""
    }

    /// Blank text removes them.
    func set(
        _ arguments: String, for configuration: RunConfiguration, of project: Project
    ) -> Result<Void, StoreError> {
        var updated = values
        let text = arguments.trimmed
        updated[configuration.memoryKey(in: project)] = text.isEmpty ? nil : text
        do {
            try store.save(updated)
        } catch {
            return .failure(error)
        }
        values = updated
        return .success(())
    }
}
