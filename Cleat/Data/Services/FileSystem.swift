import Foundation

/// The file system questions detection and tool lookup ask, replaceable in tests.
struct FileSystem: Sendable {
    var isDirectory: @Sendable (String) -> Bool
    var isExecutable: @Sendable (String) -> Bool

    func exists(_ path: String, asFolder: Bool) -> Bool {
        asFolder ? isDirectory(path) : isExecutable(path) && !isDirectory(path)
    }

    static let real = FileSystem(
        isDirectory: { path in
            var isDirectory: ObjCBool = false
            return FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) && isDirectory.boolValue
        },
        isExecutable: { FileManager.default.isExecutableFile(atPath: $0) })
}
