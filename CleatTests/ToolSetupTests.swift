import Foundation
import Testing
@testable import Cleat

private func fileSystem(folders: Set<String> = [], executables: Set<String> = []) -> FileSystem {
    FileSystem(isDirectory: { folders.contains($0) }, isExecutable: { executables.contains($0) })
}

private func detector(
    app: [String: String] = [:], shell: [String: String] = [:], commands: [String: String] = [:],
    files: FileSystem
) -> ToolDetectionService {
    ToolDetectionService(
        appEnvironment: app, shellEnvironment: { shell },
        commandOutput: { path, _ in commands[path] }, fileSystem: files, home: "/home/me")
}

struct ToolDetectionTests {
    @Test(arguments: [
        (["ANDROID_HOME": "/a", "ANDROID_SDK_ROOT": "/b"], ["ANDROID_HOME": "/c"], "/a"),
        (["ANDROID_SDK_ROOT": "/b"], ["ANDROID_HOME": "/c"], "/b"),
        ([:], ["ANDROID_HOME": "/c"], "/c"),
        ([:], [:], "/home/me/Library/Android/sdk"),
    ])
    func androidSDKFollowsTheDocumentedOrder(app: [String: String], shell: [String: String], expected: String) async {
        let files = fileSystem(folders: ["/a", "/b", "/c", "/home/me/Library/Android/sdk"])
        let found = await detector(app: app, shell: shell, files: files).detect()
        #expect(found[.androidSDK]?.path == expected)
    }

    @Test func findsToolsInTheSDKAndOnTheShellPath() async {
        let files = fileSystem(
            folders: ["/sdk", "/xcode"],
            executables: ["/sdk/platform-tools/adb", "/shims/flutter", "/studio/bin/java"])
        let found = await detector(
            app: ["ANDROID_HOME": "/sdk"], shell: ["PATH": "/bin:/shims", "JAVA_HOME": "/studio"],
            commands: ["/usr/bin/xcode-select": "/xcode"], files: files
        ).detect()
        #expect(found[.adb]?.path == "/sdk/platform-tools/adb")
        #expect(found[.emulator] == nil)
        #expect(found[.flutter]?.path == "/shims/flutter")
        #expect(found[.xcodeDeveloper]?.path == "/xcode")
        #expect(found[.jdk]?.path == "/studio")
        #expect(found[.bundletool] == nil)
    }

    @Test func shellEnvironmentSkipsStartupNoise() {
        let text = "welcome\n__CLEAT_ENV__\nPATH=/a:/b\0MULTI=1\n2\0"
        #expect(ShellEnvironmentService.parse(text) == ["PATH": "/a:/b", "MULTI": "1\n2"])
    }
}

@MainActor
struct ToolPathsViewModelTests {
    private let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

    private func model(_ mode: ToolPathsViewModel.Mode, repository: SettingsRepository) -> ToolPathsViewModel {
        let files = fileSystem(folders: ["/home/me/Library/Android/sdk"],
                               executables: ["/home/me/Library/Android/sdk/platform-tools/adb"])
        return ToolPathsViewModel(
            mode: mode, repository: repository, detector: detector(files: files),
            checker: ToolCheckService(runner: ProcessRunner(), shellEnvironment: { [:] }, fileSystem: files))
    }

    @Test func onboardingFillsDetectedValuesAndSavesOnContinue() async {
        let repository = SettingsRepository(directory: directory)
        let model = model(.onboarding, repository: repository)
        await model.load()
        #expect(!repository.hasSavedSettings)
        #expect(model.value(.androidSDK) == "/home/me/Library/Android/sdk")
        #expect(model.finishOnboarding())
        #expect(SettingsRepository(directory: directory).settings.path(.adb)
            == "/home/me/Library/Android/sdk/platform-tools/adb")
    }

    @Test func savedValueWinsOverDetection() async {
        let repository = SettingsRepository(directory: directory)
        _ = repository.save(AppSettings(toolPaths: [.androidSDK: "/custom"]))
        let model = model(.settings, repository: repository)
        await model.load()
        await model.detectAgain()
        #expect(model.value(.androidSDK) == "/custom")
        #expect(model.suggestions[.androidSDK]?.path == "/home/me/Library/Android/sdk")
        #expect(repository.settings.path(.androidSDK) == "/custom")
        await model.accept(.androidSDK)
        #expect(repository.settings.path(.androidSDK) == "/home/me/Library/Android/sdk")
    }
}

@MainActor
struct ToolInvokerTests {
    private let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

    @Test func reportsAMissingSavedToolPathAndKeepsIt() async {
        let repository = SettingsRepository(directory: directory)
        _ = repository.save(AppSettings(toolPaths: [.adb: "/gone/adb"]))
        let alerts = ToolAlerts()
        let runner = ProcessRunner()
        let tools = ToolInvoker(settings: repository, runner: runner,
                                shell: ShellEnvironmentService(runner: runner, base: [:]), alerts: alerts)
        let result = await tools.run(.adb, ["version"])
        #expect(result == .failure(.missing(.adb, path: "/gone/adb")))
        #expect(alerts.missing == [.adb])
        #expect(repository.settings.path(.adb) == "/gone/adb")
    }

    @Test func xcrunIsTheSystemShimButChecksTheSavedDirectory() {
        #expect(Tool.xcrun.executable(at: "/xcode") == "/usr/bin/xcrun")
        #expect(Tool.xcrun.requiredFile(at: "/xcode") == "/xcode/usr/bin/xcodebuild")
        #expect(Tool.adb.requiredFile(at: "/sdk/adb") == "/sdk/adb")
    }

    @Test func toolEnvironmentComesFromTheSavedPaths() {
        let settings = AppSettings(toolPaths: [.androidSDK: "/sdk", .jdk: "/jdk", .xcodeDeveloper: "/xcode"])
        let environment = ToolInvoker.environment(["JAVA_HOME": "/other"], settings: settings)
        #expect(environment["ANDROID_HOME"] == "/sdk")
        #expect(environment["JAVA_HOME"] == "/jdk")
        #expect(environment["DEVELOPER_DIR"] == "/xcode")
    }
}
