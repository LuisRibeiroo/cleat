import Foundation
import Testing
@testable import Cleat

private let workspace = "/w"
private let resolver = VariableResolver(workspace: workspace, environment: ["TOKEN": "abc"])

private func object(_ json: String) -> [String: Any] {
    JSONC.object(from: json) as! [String: Any]
}

private func tasks(_ json: String) -> TaskTranslator {
    TaskTranslator(file: object(json), resolver: resolver)
}

private func launch(_ json: String, tasksJSON: String = "{}") -> [RunConfiguration] {
    LaunchTranslator(resolver: resolver, tasks: tasks(tasksJSON), readFile: { path in
        path == "/w/.env" ? "# c\nexport A=1\nB=\"two words\"\n" : nil
    }).configurations(file: object(json))
}

private func step(_ configuration: RunConfiguration?) -> CommandStep? {
    guard case let .command(step)? = configuration?.kind else { return nil }
    return step
}

private func flutter(_ configuration: RunConfiguration?) -> FlutterLaunch? {
    guard case let .flutter(launch)? = configuration?.kind else { return nil }
    return launch
}

struct VariableResolverTests {
    @Test func resolvesWorkspaceAndEnvironment() throws {
        #expect(try resolver.resolve("${workspaceFolder}/a/${env:TOKEN}${env:NONE}") == "/w/a/abc")
        #expect(try resolver.folder("sub/../app") == "/w/app")
        #expect(try resolver.folder(nil) == "/w")
    }

    @Test(arguments: ["${input:name}", "${command:pick}", "${file}"])
    func rejectsWhatOnlyTheEditorKnows(text: String) {
        #expect(throws: Untranslatable.self) { try resolver.resolve(text) }
    }
}

struct TaskTranslatorTests {
    @Test func translatesShellProcessAndNpm() {
        let configurations = tasks("""
        {"options": {"env": {"G": "1"}}, "tasks": [
          {"label": "s", "type": "shell", "command": "make", "args": ["a b", {"value": "x y", "quoting": "weak"}],
           "options": {"cwd": "${workspaceFolder}/sub", "env": {"K": "${env:TOKEN}"}}},
          {"label": "p", "type": "process", "command": "tool", "args": ["--x"], "osx": {"command": "mactool"}},
          {"type": "npm", "script": "dev", "path": "web"}
        ]}
        """).configurations()
        #expect(configurations.map(\.name) == ["s", "p", "npm: dev"])
        #expect(step(configurations[0])?.line == .shell("make 'a b' \"x y\""))
        #expect(step(configurations[0])?.workingDirectory == "/w/sub")
        #expect(step(configurations[0])?.environment == ["K": "abc"])
        #expect(step(configurations[1])?.line == .process(executable: "mactool", arguments: ["--x"]))
        #expect(step(configurations[1])?.environment == ["G": "1"])
        #expect(step(configurations[2])?.line == .process(executable: "npm", arguments: ["run", "dev"]))
        #expect(step(configurations[2])?.workingDirectory == "/w/web")
    }

    @Test func buildsTheDependencyPlan() throws {
        let plan = try tasks("""
        {"tasks": [
          {"label": "all", "dependsOn": ["a", "b"], "dependsOrder": "sequence"},
          {"label": "a", "type": "shell", "command": "a"},
          {"label": "b", "type": "shell", "command": "b", "dependsOn": "a", "isBackground": true}
        ]}
        """).plan(forLabel: "all")
        #expect(plan.step == nil)
        #expect(plan.runsDependenciesInSequence)
        #expect(plan.dependencies.map(\.label) == ["a", "b"])
        #expect(plan.dependencies[1].dependencies.map(\.label) == ["a"])
        #expect(plan.dependencies[1].step?.isBackground == true)
    }

    @Test func listsWhatItCannotRunWithTheReason() {
        let configurations = tasks("""
        {"tasks": [
          {"label": "in", "type": "shell", "command": "echo ${input:x}"},
          {"label": "loop", "type": "shell", "command": "x", "dependsOn": "loop"},
          {"label": "gulp", "type": "gulp", "task": "build"},
          {"label": "gone", "type": "shell", "command": "x", "dependsOn": "nope"}
        ]}
        """).configurations()
        #expect(configurations.count == 4)
        #expect(configurations.allSatisfy { $0.unavailableReason != nil })
    }
}

struct LaunchTranslatorTests {
    @Test func translatesDart() throws {
        let found = launch("""
        {"configurations": [{"name": "dev", "type": "dart", "request": "launch", "program": "lib/main_dev.dart",
          "args": ["--dart-define=K=${env:TOKEN}"], "toolArgs": ["--no-pub"], "flutterMode": "profile",
          "cwd": "app", "env": {"E": "1"}}]}
        """)
        let launch = try #require(flutter(found.first))
        #expect(launch.workingDirectory == "/w/app")
        #expect(launch.environment == ["E": "1"])
        #expect(launch.commandArguments(deviceID: "d1") == [
            "run", "--machine", "-d", "d1", "-t", "lib/main_dev.dart", "--profile",
            "--no-pub", "--dart-define=K=abc",
        ])
        #expect(found.first?.needsDevice == true)
    }

    @Test func aFixedDeviceNeedsNoPicker() {
        let found = launch(#"{"configurations": [{"name": "d", "type": "dart", "deviceId": "chrome"}]}"#)
        #expect(found.first?.needsDevice == false)
        #expect(flutter(found.first)?.commandArguments(deviceID: nil) == ["run", "--machine", "-d", "chrome", "--debug"])
    }

    @Test func translatesNodeAndPython() {
        let found = launch("""
        {"configurations": [
          {"name": "n", "type": "pwa-node", "runtimeArgs": ["-r", "x"], "program": "${workspaceFolder}/s.js",
           "args": ["1"], "envFile": ".env", "env": {"A": "2"}},
          {"name": "m", "type": "debugpy", "module": "uvicorn", "args": ["app:app"]},
          {"name": "p", "type": "python", "python": "/v/python", "program": "run.py"}
        ]}
        """)
        #expect(step(found[0])?.line == .process(executable: "node", arguments: ["-r", "x", "/w/s.js", "1"]))
        #expect(step(found[0])?.environment == ["A": "2", "B": "two words"])
        #expect(step(found[1])?.line == .process(executable: "python3", arguments: ["-m", "uvicorn", "app:app"]))
        #expect(step(found[2])?.line == .process(executable: "/v/python", arguments: ["run.py"]))
    }

    @Test func neverDropsAnEntry() {
        let found = launch("""
        {"configurations": [
          {"name": "a", "type": "dart", "request": "attach"},
          {"name": "u", "type": "lldb"},
          {"name": "v", "type": "node", "program": "${command:pickProcess}"},
          {"name": "t", "type": "node", "program": "x", "preLaunchTask": "missing"},
          {"name": "e", "type": "node", "program": "x", "envFile": "no.env"}
        ], "compounds": [{"name": "all", "configurations": ["a"]}]}
        """)
        #expect(found.map(\.name) == ["a", "u", "v", "t", "e", "all"])
        #expect(found.allSatisfy { $0.unavailableReason?.isEmpty == false })
    }

    @Test func preLaunchTaskBecomesAPrerequisite() {
        let found = launch(
            #"{"configurations": [{"name": "n", "type": "node", "program": "x", "preLaunchTask": "build"}]}"#,
            tasksJSON: #"{"tasks": [{"label": "build", "type": "shell", "command": "make"}]}"#)
        #expect(found.first?.prerequisites?.step?.line == .shell("make"))
    }
}

struct RunConfigurationBuilderTests {
    @Test func flutterEntryPointsTimesFlavors() {
        let folder = TemporaryFolder([
            "lib/main.dart": "", "lib/main_dev.dart": "", "lib/app.dart": "",
            ".vscode/settings.json": #"{"dart.flutterRunAdditionalArgs": ["--no-pub"]}"#,
        ])
        var project = Project(path: folder.path, stacks: [.flutter])
        #expect(RunConfigurationBuilder.configurations(for: project, environment: [:]).map(\.name) == ["main", "main_dev"])
        project.androidVariants = DetectedOptions(values: ["app": ["devDebug", "devRelease", "debug"]], detectedAt: .now)
        project.iosSchemes = DetectedOptions(values: IOSSchemes(schemes: ["Runner", "prod"], configurations: []), detectedAt: .now)
        let configurations = RunConfigurationBuilder.configurations(for: project, environment: [:])
        #expect(configurations.map(\.name) == ["main · dev", "main · prod", "main_dev · dev", "main_dev · prod"])
        #expect(flutter(configurations.first)?.toolArguments == ["--no-pub"])
    }

    @Test func androidOffersDebugUntilVariantsAreKnown() {
        var project = Project(path: "/p", stacks: [.android], androidModules: ["app"])
        #expect(RunConfigurationBuilder.configurations(for: project, environment: [:]).map(\.name) == ["app · debug"])
        project.androidVariants = DetectedOptions(values: ["app": ["debug", "release"]], detectedAt: .now)
        #expect(RunConfigurationBuilder.configurations(for: project, environment: [:]).count == 2)
    }

    @Test func iosDebugComesFirst() {
        let folder = TemporaryFolder(["App.xcodeproj/p": ""])
        var project = Project(path: folder.path, stacks: [.ios])
        #expect(RunConfigurationBuilder.configurations(for: project, environment: [:]).isEmpty)
        project.iosSchemes = DetectedOptions(
            values: IOSSchemes(schemes: ["App"], configurations: ["Release", "Debug"]), detectedAt: .now)
        #expect(RunConfigurationBuilder.configurations(for: project, environment: [:]).map(\.name)
            == ["App · Debug", "App · Release"])
    }
}

struct OptionParserTests {
    @Test @MainActor func readsSchemesAfterWarnings() throws {
        let found = try OptionDetectionService.parseSchemes(
            "warning: x\n{\"project\": {\"schemes\": [\"A\"], \"configurations\": [\"Debug\"]}}")
        #expect(found == IOSSchemes(schemes: ["A"], configurations: ["Debug"]))
        #expect(throws: ToolError.self) { try OptionDetectionService.parseSchemes("nothing") }
    }

    @Test @MainActor func leavesOutSwiftPackageSchemes() {
        let found = IOSSchemes(schemes: ["FlutterFramework", "Runner", "dev"], configurations: ["Debug"])
        let folder = TemporaryFolder([
            "Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme": "",
            "Runner.xcodeproj/xcuserdata/me.xcuserdatad/xcschemes/dev.xcscheme": "",
        ])
        #expect(OptionDetectionService.keepingOwnSchemes(found, at: folder.path).schemes == ["Runner", "dev"])
        // Schemes Xcode creates on its own leave no file; keep them all then.
        #expect(OptionDetectionService.keepingOwnSchemes(found, at: TemporaryFolder().path) == found)
    }

    @Test @MainActor func readsVariantsFromInstallTasks() {
        let text = """
        Install tasks
        -------------
        installDebug - Installs the Debug build.
        installDevRelease
        installDebugAndroidTest - Installs the android (on device) tests.
        uninstallAll - Uninstall all applications.
        """
        #expect(OptionDetectionService.parseVariants(text) == ["debug", "devRelease"])
    }
}

struct AttachTranslationTests {
    @Test func aDartAttachEntryBecomesFlutterAttach() throws {
        let found = launch("""
        {"configurations": [
          {"name": "a", "type": "dart", "request": "attach", "program": "lib/main_dev.dart",
           "vmServiceUri": "http://127.0.0.1:1/x=/", "flutterMode": "profile", "args": ["--dart-define=K=${env:TOKEN}"]},
          {"name": "p", "type": "dart", "request": "attach", "vmServiceUri": "${command:dart.promptForVmService}"}
        ]}
        """)
        let attached = try #require(flutter(found.first))
        #expect(attached.attaches)
        #expect(attached.commandArguments(deviceID: "d1") == [
            "attach", "--machine", "-d", "d1", "-t", "lib/main_dev.dart", "--debug-url", "http://127.0.0.1:1/x=/",
            "--profile", "--dart-define=K=abc",
        ])
        #expect(found.first?.needsDevice == true)
        #expect(flutter(found.last)?.commandArguments(deviceID: nil) == ["attach", "--machine", "--debug"])
    }

    @Test func otherTypesAndUnknownVariablesStayUnavailable() {
        let found = launch("""
        {"configurations": [
          {"name": "n", "type": "node", "request": "attach", "port": 9229},
          {"name": "v", "type": "dart", "request": "attach", "vmServiceUri": "${input:uri}"}
        ]}
        """)
        #expect(found.allSatisfy { $0.unavailableReason?.isEmpty == false })
    }

    @Test func aDerivedFlutterRecipeOffersAttachWithoutItsFlavor() throws {
        var recipe = FlutterLaunch(workingDirectory: "/w")
        recipe.flavor = "dev"
        let derived = RunConfiguration(name: "main · dev", source: .stack(.flutter), kind: .flutter(recipe))
        let attach = try #require(derived.attachVariant)
        #expect(attach.name == "main · dev · attach")
        #expect(attach.id != derived.id)
        #expect(flutter(attach)?.commandArguments(deviceID: nil) == ["attach", "--machine", "--debug"])
        #expect(attach.commandPreview(extraArguments: "-v") == "flutter attach --debug -v")
        #expect(attach.attachVariant == nil)
        #expect(derived.composableVariants.map(\.name) == [
            "main · dev", "main · dev · profile", "main · dev · release", "main · dev · attach",
        ])
        let editor = RunConfiguration(name: "e", source: .launch, kind: .flutter(recipe))
        #expect(editor.attachVariant == nil)
    }
}
