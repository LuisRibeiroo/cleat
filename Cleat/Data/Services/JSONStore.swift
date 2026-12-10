import Foundation

struct StoreError: LocalizedError, Equatable {
    var message: String
    var errorDescription: String? { message }
}

/// One `Codable` value in one JSON file.
struct JSONStore<Value: Codable> {
    let url: URL

    init(directory: URL, name: String) {
        url = directory.appending(path: "\(name).json")
    }

    var exists: Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    /// `nil` when nothing was saved yet.
    func load() throws(StoreError) -> Value? {
        guard exists else { return nil }
        do {
            return try JSONDecoder().decode(Value.self, from: Data(contentsOf: url))
        } catch {
            throw StoreError(message: "Could not read \(url.lastPathComponent): \(error.localizedDescription)")
        }
    }

    func save(_ value: Value) throws(StoreError) {
        do {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(value).write(to: url, options: .atomic)
        } catch {
            throw StoreError(message: "Could not save \(url.lastPathComponent): \(error.localizedDescription)")
        }
    }
}
