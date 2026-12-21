import Foundation
import Testing
@testable import Cleat

/// `cleat init` writes to someone's own files: what it adds, and what it leaves alone.
struct ProjectSetupTests {
    private let store = ContextFileStore()

    private func scan(_ folder: TemporaryFolder) throws -> ProjectScan {
        try store.scan(root: store.root(for: folder.path).get()).get()
    }

    private func setUp(_ folder: TemporaryFolder, _ layout: SetupLayout, update: Bool = false) throws {
        let found = try scan(folder)
        try store.apply(ProjectSetup.changes(found, layout: layout, update: update), root: found.root).get()
    }

    private func read(_ name: String, in folder: TemporaryFolder) throws -> String {
        try String(contentsOf: folder.url.appending(path: name), encoding: .utf8)
    }

    @Test func settingUpTwiceKeepsWhatWasThereAndAnUpdateOnlyTouchesTheBlock() throws {
        let folder = TemporaryFolder(["AGENTS.md": "# App\n\nRun with `flutter run`.\n", ".git/HEAD": ""])
        try FileManager.default.createSymbolicLink(
            atPath: folder.url.appending(path: "CLAUDE.md").path(percentEncoded: false), withDestinationPath: "AGENTS.md")
        let before = try scan(folder)
        #expect(before.files.map(\.path) == ["AGENTS.md"] && before.files.first?.aliases == ["CLAUDE.md"])
        #expect(RunLines.find(in: before.files).map(\.line) == [3])
        #expect(try ProjectSetup.layout(of: before) == nil)

        try setUp(folder, .separate)
        let first = try read("AGENTS.md", in: folder)
        #expect(first.hasPrefix("# App\n\nRun with `flutter run`.\n\n<!-- cleat:start -->"))
        #expect(first.contains("(CLEAT.md)") && !first.contains(CleatGuide.signature))
        #expect(try ProjectSetup.isConfigured(scan(folder)))

        folder.write(try read("CLEAT.md", in: folder) + "Our own note.\n", to: "CLEAT.md")
        folder.write(first + "More of ours.\n", to: "AGENTS.md")
        try setUp(folder, .separate)
        #expect(try read("AGENTS.md", in: folder) == first + "More of ours.\n")

        folder.write(try read("CLEAT.md", in: folder).replacingOccurrences(of: "### Limits", with: "### Old"), to: "CLEAT.md")
        try setUp(folder, .separate, update: true)
        let guide = try read("CLEAT.md", in: folder)
        #expect(guide.contains("### Limits") && !guide.contains("### Old") && guide.hasSuffix("Our own note.\n"))
        let link = folder.url.appending(path: "CLAUDE.md").path(percentEncoded: false)
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: link) == "AGENTS.md")
    }

    @Test func insideAContextFileTheOthersPointAtItAndAnEmptyProjectGetsBothNames() throws {
        let folder = TemporaryFolder(["agents.md": "# A\n", ".github/copilot-instructions.md": "# C\n", ".git/HEAD": ""])
        try setUp(folder, .inline("agents.md"))
        #expect(try read("agents.md", in: folder).contains(CleatGuide.signature))
        #expect(try read(".github/copilot-instructions.md", in: folder).contains("(../agents.md)"))
        #expect(try ProjectSetup.layout(of: scan(folder)) == .inline("agents.md"))

        let empty = TemporaryFolder([".git/HEAD": ""])
        try setUp(empty, .inline("AGENTS.md"))
        #expect(try read("CLAUDE.md", in: empty).contains(CleatGuide.signature))
    }

    @Test func aMarkerWithoutItsPairStopsBeforeAnythingIsWritten() throws {
        let folder = TemporaryFolder(["AGENTS.md": "# A\n<!-- cleat:start -->\nmine\n", ".git/HEAD": ""])
        #expect(throws: SetupError.self) { try setUp(folder, .separate) }
        #expect(!FileManager.default.fileExists(atPath: folder.url.appending(path: "CLEAT.md").path(percentEncoded: false)))
    }

    @Test func theGuideNamesEveryCommandOfTheCommandLine() throws {
        let process = Process()
        process.executableURL = Bundle.main.bundleURL.appending(path: "Contents/Helpers/cleat")
        process.arguments = ["--help"]
        let out = Pipe()
        process.standardOutput = out
        try process.run()
        let help = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        let section = try #require(help.components(separatedBy: "SUBCOMMANDS:").last?.components(separatedBy: "\n\n").first)
        // A name is indented by two spaces; the rest of a description by more.
        let names = section.split(separator: "\n").filter { $0.hasPrefix("  ") && !$0.hasPrefix("   ") }
            .compactMap { $0.split(whereSeparator: { " ,".contains($0) }).first.map(String.init) }
        #expect(Set(names) == Set(CleatGuide.commands))
        #expect(names.allSatisfy { CleatGuide.guide.contains("cleat \($0)") })
    }
}
