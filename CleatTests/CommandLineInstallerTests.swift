import Foundation
import Testing
@testable import Cleat

struct CommandLineInstallerTests {
    private func sandbox() throws -> (helper: URL, folder: URL) {
        let root = FileManager.default.temporaryDirectory.appending(path: "cleat-cli-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let helper = root.appending(path: "Helpers/cleat")
        try FileManager.default.createDirectory(at: helper.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data().write(to: helper)
        return (helper, root.appending(path: "bin"))
    }

    @Test func installingLinksTheHelperAndRepointsAnOlderLink() throws {
        let (helper, folder) = try sandbox()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: folder.appending(path: "cleat"), withDestinationURL: URL(filePath: "/old/cleat"))
        let installer = CommandLineInstaller(helper: helper, folder: folder)
        #expect(installer.status(searchPath: nil).link == .pointsElsewhere("/old/cleat"))
        try installer.install().get()
        let destination = try FileManager.default.destinationOfSymbolicLink(atPath: installer.link.path(percentEncoded: false))
        #expect(destination == helper.path(percentEncoded: false))
        #expect(installer.status(searchPath: folder.path(percentEncoded: false)).isOnPath)
    }

    @Test func aFileThatIsNotALinkIsNeverOverwritten() throws {
        let (helper, folder) = try sandbox()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "cleat")
        try Data("mine".utf8).write(to: file)
        let installer = CommandLineInstaller(helper: helper, folder: folder)
        #expect(installer.status(searchPath: nil).link == .blocked)
        guard case .failure(.blocked(file.path(percentEncoded: false))) = installer.install() else {
            Issue.record("expected blocked")
            return
        }
        #expect(try String(contentsOf: file, encoding: .utf8) == "mine")
    }
}
