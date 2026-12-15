import Foundation

/// The Log Files under the configured folder: `<project>/<id>.log` and
/// `devices/<device>/<id>.log`.
///
/// Only files laid out and named like that are listed or deleted, so choosing a folder that
/// holds other logs never puts them at risk.
enum LogFileStore {
    static let devicesFolder = "devices"

    /// A name usable as one folder.
    static func folderName(_ name: String) -> String {
        let safe = name.replacing(/[\/:]/, with: "-").trimmed
        return safe.isEmpty || safe.hasPrefix(".") || safe == devicesFolder ? "_\(safe)" : safe
    }

    static func url(root: String, folder: String, id: UUID) -> URL {
        URL(filePath: root).appending(path: folder).appending(path: "\(id.uuidString).log")
    }

    /// Whether the Project folder named `folder` holds any Log File.
    static func hasFiles(in root: String, folder: String) -> Bool {
        !files(inFolder: URL(filePath: root).appending(path: folder), isDevice: false).isEmpty
    }

    /// Newest first.
    static func files(in root: String) -> [LogFile] {
        let root = URL(filePath: root)
        let devices = root.appending(path: devicesFolder)
        let projects = folders(in: root).filter { $0.lastPathComponent != devicesFolder }
        let found = projects.flatMap { files(inFolder: $0, isDevice: false) }
            + folders(in: devices).flatMap { files(inFolder: $0, isDevice: true) }
        return found.sorted { $0.modifiedAt > $1.modifiedAt }
    }

    /// Deletes the Log Files not written to for `days`, except those in `keeping`.
    @discardableResult
    static func deleteExpired(in root: String, days: Int, now: Date = .now, keeping: Set<URL> = []) -> Int {
        let limit = now.addingTimeInterval(-TimeInterval(max(days, 1)) * 86_400)
        let kept = Set(keeping.map(\.standardizedFileURL.path))
        return files(in: root)
            .filter { $0.modifiedAt < limit && !kept.contains($0.url.standardizedFileURL.path) }
            .count { (try? FileManager.default.removeItem(at: $0.url)) != nil }
    }

    /// The last `limit` bytes, from the start of a line.
    static func tail(of url: URL, limit: Int) throws -> [String] {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let size = try handle.seekToEnd()
        let start = size > UInt64(limit) ? size - UInt64(limit) : 0
        try handle.seek(toOffset: start)
        var splitter = LineSplitter()
        var lines = splitter.add(try handle.readToEnd() ?? Data()) + splitter.finish()
        if start > 0, !lines.isEmpty { lines.removeFirst() }
        return lines
    }

    private static func folders(in url: URL) -> [URL] {
        contents(url).filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true }
    }

    private static func contents(_ url: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(
            at: url, includingPropertiesForKeys: [.isDirectoryKey], options: .skipsHiddenFiles)) ?? []
    }

    private static func files(inFolder folder: URL, isDevice: Bool) -> [LogFile] {
        contents(folder).compactMap { url in
            guard url.pathExtension == "log",
                  UUID(uuidString: url.deletingPathExtension().lastPathComponent) != nil,
                  let values = try? url.resourceValues(
                    forKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]),
                  values.isRegularFile == true
            else { return nil }
            return LogFile(
                url: url, group: folder.lastPathComponent, isDevice: isDevice,
                size: values.fileSize ?? 0, modifiedAt: values.contentModificationDate ?? .distantPast)
        }
    }
}
