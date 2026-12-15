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

    @Test func installingLinksTheHelperAndCreatesTheFolder() throws {
        let (helper, folder) = try sandbox()
        let installer = CommandLineInstaller(helper: helper, folder: folder)
        #expect(installer.status(searchPath: nil).link == .notInstalled)
        try installer.install().get()
        let destination = try FileManager.default.destinationOfSymbolicLink(atPath: installer.link.path(percentEncoded: false))
        #expect(destination == helper.path(percentEncoded: false))
        #expect(installer.status(searchPath: nil).link == .installed)
    }

    @Test func installingTwiceIsFine() throws {
        let (helper, folder) = try sandbox()
        let installer = CommandLineInstaller(helper: helper, folder: folder)
        try installer.install().get()
        try installer.install().get()
        #expect(installer.status(searchPath: nil).link == .installed)
    }

    @Test func aLinkToAnotherCopyIsRepointed() throws {
        let (helper, folder) = try sandbox()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: folder.appending(path: "cleat"), withDestinationURL: URL(filePath: "/old/cleat"))
        let installer = CommandLineInstaller(helper: helper, folder: folder)
        let status = installer.status(searchPath: nil)
        #expect(status.link == .pointsElsewhere("/old/cleat"))
        #expect(status.canInstall)
        #expect(status.buttonTitle == "Update link")
        try installer.install().get()
        #expect(installer.status(searchPath: nil).link == .installed)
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

    @Test func aMissingHelperFailsVisibly() throws {
        let (helper, folder) = try sandbox()
        try FileManager.default.removeItem(at: helper)
        let result = CommandLineInstaller(helper: helper, folder: folder).install()
        guard case .failure(.helperMissing) = result else {
            Issue.record("expected helperMissing")
            return
        }
    }

    @Test func thePathCheckLooksForTheWholeFolder() throws {
        let (helper, folder) = try sandbox()
        let path = folder.path(percentEncoded: false)
        let installer = CommandLineInstaller(helper: helper, folder: folder)
        try installer.install().get()
        #expect(installer.status(searchPath: "/usr/bin:\(path)").isOnPath)
        #expect(!installer.status(searchPath: "/usr/bin:\(path)/more").isOnPath)
        #expect(!installer.status(searchPath: nil).isOnPath)
        #expect(installer.status(searchPath: "/usr/bin").pathAdvice != nil)
        #expect(installer.status(searchPath: path).pathAdvice == nil)
    }
}
