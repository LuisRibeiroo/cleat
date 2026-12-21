import Foundation
import Testing
@testable import Cleat

/// "Set Up Agents…": the agent is opened in the Project's folder, or the person is told why not.
@MainActor
struct AgentSetupTests {
    @Test func opensTheAgentFoundOnThePathInTheProjectFolder() async throws {
        let data = TemporaryFolder()
        let settings = SettingsRepository(directory: data.url)
        var opened: URL?
        let launcher = AgentTerminalLauncher(
            scriptFolder: data.url, helpers: URL(filePath: "/Applications/Cleat.app/Contents/Helpers"),
            open: { opened = $0; return true })
        let model = AgentSetupViewModel(services: .init(
            settings: settings, launcher: launcher,
            skill: SkillInstaller(source: data.url, home: data.url), environment: { ["PATH": "/opt/bin"] },
            fileSystem: FileSystem(isDirectory: { _ in false }, isExecutable: { $0 == "/opt/bin/gemini" })))

        model.start(projectName: "app", folder: "/work/my app")
        await model.load()
        #expect(model.kind == .gemini && model.command == "/opt/bin/gemini")
        await model.open.execute()
        let script = try String(contentsOf: try #require(opened), encoding: .utf8)
        #expect(script.contains("cd -- '/work/my app'"))
        #expect(script.contains("'/opt/bin/gemini' '-i' 'Run `cleat init` and follow its instructions.'"))
        #expect(settings.settings.agentCommands["gemini"] == "/opt/bin/gemini")

        model.command = "/opt/bin/missing"
        await model.open.execute()
        #expect(model.open.error != nil)
    }
}
