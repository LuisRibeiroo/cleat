import Foundation

/// Appends the lines of one Log Stream to its Log File.
final class LogFileWriter {
    let url: URL
    private let handle: FileHandle

    init(url: URL) throws {
        let folder = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if !FileManager.default.fileExists(atPath: url.path) {
            try Data().write(to: url)
        }
        handle = try FileHandle(forWritingTo: url)
        try handle.seekToEnd()
        self.url = url
    }

    func write(_ lines: [ParsedLine]) throws {
        guard !lines.isEmpty else { return }
        try handle.write(contentsOf: Self.data(lines.map(\.text)))
    }

    static func data(_ lines: [String]) -> Data {
        Data((lines.joined(separator: "\n") + "\n").utf8)
    }

    deinit {
        try? handle.close()
    }
}
