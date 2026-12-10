import Foundation

/// A throwaway folder with the given files.
struct TemporaryFolder {
    let url = FileManager.default.temporaryDirectory.appending(path: "cleat-tests-\(UUID().uuidString)")

    var path: String { url.path(percentEncoded: false) }

    init(_ files: [String: String] = [:]) {
        try! FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        for (name, contents) in files {
            write(contents, to: name)
        }
    }

    func write(_ contents: String, to name: String) {
        let file = url.appending(path: name)
        try! FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try! contents.write(to: file, atomically: true, encoding: .utf8)
    }
}
