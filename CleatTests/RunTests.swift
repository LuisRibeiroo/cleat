import Foundation
import Testing
@testable import Cleat

/// Tools that are shell scripts: `request` runs the script registered for a fragment of
/// the call, `run` answers with the text registered for it.
@MainActor
final class FakeTools: ToolInvoking {
    var scripts: [String: String] = [:]
    var answers: [String: String] = [:]
    private(set) var calls: [String] = []
    private(set) var requests: [ProcessRequest] = []

    func request(_ tool: Tool, _ arguments: [String], in directory: String?) async -> Result<ProcessRequest, ToolError> {
        let call = record(tool, arguments)
        let script = scripts.first { call.contains($0.key) }?.value ?? "true"
        let request = ProcessRequest(
            // The tool's arguments reach the script as "$@".
            executable: "/bin/sh", arguments: ["-c", script, "sh"] + arguments, environment: ["PATH": "/usr/bin:/bin"],
            workingDirectory: directory)
        requests.append(request)
        return .success(request)
    }

    func run(_ tool: Tool, _ arguments: [String], in directory: String?, timeout: Duration?)
        async -> Result<ProcessOutput, ToolError> {
        let call = record(tool, arguments)
        let text = answers.first { call.contains($0.key) }?.value ?? ""
        return .success(ProcessOutput(exitCode: 0, standardOutput: Data(text.utf8)))
    }

    private func record(_ tool: Tool, _ arguments: [String]) -> String {
        let call = ([String(describing: tool)] + arguments).joined(separator: " ")
        calls.append(call)
        return call
    }
}

@MainActor
private struct Harness {
    let data = TemporaryFolder()
    let tools = FakeTools()
    let logs: LogRepository
    let records: RunRecordStore
    let runs: RunRepository
    let project: Project

    init(_ files: [String: String] = [:]) {
        let folder = TemporaryFolder(files)
        project = Project(path: folder.path)
        logs = LogRepository(settings: SettingsRepository(directory: data.url))
        records = RunRecordStore(directory: data.url)
        let commands = CommandRequestBuilder(
            settings: SettingsRepository(directory: data.url),
            environment: { ["PATH": "/usr/bin:/bin", "SHELL": "/bin/sh"] })
        runs = RunRepository(
            logs: logs, runner: ProcessRunner(), records: records,
            drivers: RunDrivers(tools: tools, commands: commands, buildDirectory: data.url),
            arguments: RunArgumentsRepository(directory: data.url))
    }

    func step(_ script: String, label: String = "s", background: Bool = false) -> CommandStep {
        CommandStep(label: label, line: .shell(script), workingDirectory: project.path, isBackground: background)
    }

    func command(_ script: String, after plan: TaskPlan? = nil) -> RunConfiguration {
        RunConfiguration(name: "cmd", source: .tasks, kind: .command(step(script)), prerequisites: plan)
    }

    func finished(_ run: Run) async -> RunState {
        await run.task?.value
        return run.state
    }
}

@MainActor
private func device(_ kind: Device.Kind, platform: Device.Platform) -> Device {
    Device(id: "d", toolID: "SERIAL", name: "Test Device", platform: platform, kind: kind, state: .booted)
}

@MainActor
private func texts(_ run: Run) -> [String] {
    run.stream.buffer.lines.map(\.text)
}

/// Waits for something a child process does.
@MainActor
private func eventually(_ condition: () -> Bool) async -> Bool {
    for _ in 0..<200 {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(25))
    }
    return false
}

@MainActor
struct RunLifecycleTests {
    @Test func exitCodeZeroStopsAndKeepsTheOutput() async {
        let harness = Harness()
        let run = harness.runs.start(harness.command("echo hello; echo oops >&2"), of: harness.project, on: nil)
        #expect(await harness.finished(run) == .stopped(exitCode: 0))
        #expect(texts(run).contains("hello"))
        #expect(texts(run).contains("oops"))
        #expect(run.stream.isStopped)
    }

    @Test func aFailingCommandFailsWithItsExitCode() async {
        let harness = Harness()
        let run = harness.runs.start(harness.command("exit 3"), of: harness.project, on: nil)
        guard case let .failed(_, code) = await harness.finished(run) else {
            Issue.record("Expected a failure")
            return
        }
        #expect(code == 3)
    }

    @Test func stopKillsTheWholeProcessGroup() async throws {
        let harness = Harness()
        let run = harness.runs.start(
            harness.command("sleep 30 & echo child $!; wait"), of: harness.project, on: nil)
        #expect(await eventually { texts(run).contains { $0.hasPrefix("child ") } })
        #expect(run.state == .running)
        let child = try #require(texts(run).compactMap { Int32($0.dropFirst(6)) }.first)
        await harness.runs.stop(run)
        #expect(run.state == .stopped(exitCode: nil))
        #expect(await eventually { kill(child, 0) != 0 })
    }

    /// What a version-manager shim does.
    @Test func stopAlsoKillsAChildThatLeftTheGroup() async throws {
        let harness = Harness()
        let script = #"perl -e 'setpgrp(0, 0); print "child $$\n"; $| = 1; sleep 30' & wait"#
        let run = harness.runs.start(
            harness.command(script.replacingOccurrences(of: "print ", with: "$| = 1; print ")),
            of: harness.project, on: nil)
        #expect(await eventually { texts(run).contains { $0.hasPrefix("child ") } })
        let child = try #require(texts(run).compactMap { Int32($0.dropFirst(6)) }.first)
        #expect(getpgid(child) != getpgid(0))
        await harness.runs.stop(run)
        #expect(await eventually { kill(child, 0) != 0 })
    }

    @Test func aProcessThatIgnoresSIGTERMIsKilled() async {
        let harness = Harness()
        let run = harness.runs.start(
            harness.command("trap '' TERM; echo ready; while :; do sleep 1; done"), of: harness.project, on: nil)
        run.session.grace = .milliseconds(200)
        #expect(await eventually { texts(run).contains("ready") })
        await harness.runs.stop(run)
        #expect(run.state == .stopped(exitCode: nil))
    }

    @Test func restartStopsTheOldRunAndKeepsItsLog() async {
        let harness = Harness()
        let first = harness.runs.start(harness.command("sleep 30"), of: harness.project, on: nil)
        let second = await harness.runs.restart(first, of: harness.project)
        #expect(first.state == .stopped(exitCode: nil))
        #expect(harness.runs.runs.map(\.id) == [second.id])
        #expect(harness.logs.streams.count == 2)
        await harness.runs.stopAll()
        #expect(harness.runs.active.isEmpty)
    }

    @Test func extraArgumentsEndTheCommandFromTheNextStartOrRestart() async {
        let harness = Harness()
        let configuration = harness.command("echo ran")
        let first = harness.runs.start(configuration, of: harness.project, on: nil)
        _ = await harness.finished(first)
        _ = harness.runs.setExtraArguments(" 'two words' ", for: configuration, of: harness.project)
        let second = await harness.runs.restart(first, of: harness.project)
        _ = await harness.finished(second)
        #expect(texts(second).contains("ran two words"))
        #expect(RunArgumentsRepository(directory: harness.data.url)
            .arguments(for: configuration, of: harness.project) == "'two words'")
        _ = harness.runs.setExtraArguments("", for: configuration, of: harness.project)
        let third = await harness.runs.restart(second, of: harness.project)
        _ = await harness.finished(third)
        #expect(texts(third).contains("ran"))
    }

    @Test func closingTheLogStreamStopsAndForgetsTheRun() async {
        let harness = Harness()
        let run = harness.runs.start(harness.command("sleep 30"), of: harness.project, on: nil)
        await harness.logs.close(run.stream.id)
        #expect(run.state == .stopped(exitCode: nil))
        #expect(harness.runs.runs.isEmpty)
    }
}

@MainActor
struct PrerequisiteTests {
    private func plan(_ harness: Harness, _ steps: [(String, String)], sequence: Bool) -> TaskPlan {
        TaskPlan(
            label: "root",
            dependencies: steps.map { TaskPlan(label: $0.0, step: harness.step($0.1, label: $0.0)) },
            runsDependenciesInSequence: sequence)
    }

    @Test func sequentialTasksRunInOrderBeforeTheCommand() async {
        let harness = Harness()
        let plan = plan(harness, [("a", "sleep 0.2; echo one"), ("b", "echo two")], sequence: true)
        let run = harness.runs.start(harness.command("echo three", after: plan), of: harness.project, on: nil)
        #expect(await harness.finished(run) == .stopped(exitCode: 0))
        #expect(texts(run).filter { ["one", "two", "three"].contains($0) } == ["one", "two", "three"])
    }

    @Test func parallelTasksDoNotWaitForEachOther() async {
        let harness = Harness()
        let plan = plan(harness, [("a", "sleep 0.3; echo slow"), ("b", "echo fast")], sequence: false)
        let run = harness.runs.start(harness.command("true", after: plan), of: harness.project, on: nil)
        _ = await harness.finished(run)
        #expect(texts(run).filter { ["slow", "fast"].contains($0) } == ["fast", "slow"])
    }

    @Test func aFailedTaskStopsTheRunBeforeTheCommand() async {
        let harness = Harness()
        let plan = plan(harness, [("a", "exit 2")], sequence: false)
        let run = harness.runs.start(harness.command("echo never", after: plan), of: harness.project, on: nil)
        guard case .failed = await harness.finished(run) else {
            Issue.record("Expected a failure")
            return
        }
        #expect(!texts(run).contains("never"))
    }

    @Test func aBackgroundTaskDoesNotBlockAndEndsWithTheRun() async {
        let harness = Harness()
        let watcher = harness.step("echo watching; sleep 30", label: "w", background: true)
        let plan = TaskPlan(label: "root", dependencies: [TaskPlan(label: "w", step: watcher)])
        let run = harness.runs.start(harness.command("sleep 0.5", after: plan), of: harness.project, on: nil)
        #expect(await harness.finished(run) == .stopped(exitCode: 0))
        #expect(texts(run).contains("watching"))
    }
}

@MainActor
struct LeftoverTests {
    private func sleeper() throws -> any RunningProcess {
        try ProcessRunner().spawn(ProcessRequest(executable: "/bin/sleep", arguments: ["30"]))
    }

    @Test func offersAndStopsWhatSurvived() async throws {
        let data = TemporaryFolder()
        let process = try sleeper()
        RunRecordStore(directory: data.url).add(process.pid, name: "old")
        let records = RunRecordStore(directory: data.url)
        let leftovers = records.leftovers()
        #expect(leftovers.map(\.pid) == [process.pid])
        await records.stop(try #require(leftovers.first))
        #expect(await process.waitForExit() == 128 + SIGTERM)
        #expect(RunRecordStore(directory: data.url).leftovers().isEmpty)
    }

    @Test func neverSignalsAReusedPID() async throws {
        let data = TemporaryFolder()
        let process = try sleeper()
        let records = RunRecordStore(directory: data.url)
        records.add(process.pid, name: "x")
        await records.stop(RunRecord(pid: process.pid, startedAt: 1, name: "someone else"))
        #expect(kill(process.pid, 0) == 0)
        await process.stop(grace: .seconds(1))
    }
}

@MainActor
struct FlutterRunTests {
    /// Starts an app, logs, then answers the first command it is sent.
    private let daemon = #"""
        echo 'Resolving dependencies...'
        echo '[{"event":"app.start","params":{"appId":"a1"}}]'
        echo '[{"event":"app.log","params":{"appId":"a1","log":"flutter: hi"}}]'
        echo '[{"event":"app.started","params":{"appId":"a1"}}]'
        read command
        echo "got $command"
        echo '[{"id":1,"result":{"code":0,"message":"ok"}}]'
        read command
        echo '[{"id":2,"error":"compile error"}]'
        sleep 30
        """#

    @Test func readsEventsAndReloads() async {
        let harness = Harness()
        harness.tools.scripts = ["flutter run": daemon]
        let launch = FlutterLaunch(workingDirectory: harness.project.path)
        let configuration = RunConfiguration(name: "main", source: .stack(.flutter), kind: .flutter(launch))
        let run = harness.runs.start(configuration, of: harness.project, on: device(.simulator, platform: .ios))
        #expect(await eventually { run.canReload })
        #expect(run.state == .running)
        #expect(harness.tools.calls.first == "flutter run --machine -d SERIAL --debug")

        await run.reload(fullRestart: false)
        #expect(run.reloadMessage?.hasPrefix("Reloaded in") == true)
        #expect(await eventually { texts(run).contains { $0.contains(#""fullRestart":false"#) } })
        await run.reload(fullRestart: true)
        #expect(run.reloadMessage == "compile error")

        await harness.runs.stop(run)
        #expect(texts(run).contains("Resolving dependencies..."))
        #expect(texts(run).contains("flutter: hi"))
        #expect(!texts(run).contains { $0.hasPrefix("[{") })
        #expect(!run.canReload)
    }

    /// `flutter attach --machine`: waits for the app, then speaks as `flutter run` does.
    private let attachDaemon = #"""
        echo 'Waiting for a connection from Flutter on Test Device...'
        echo '[{"event":"app.start","params":{"appId":"a1","launchMode":"attach"}}]'
        echo '[{"event":"app.log","params":{"appId":"a1","log":"flutter: hi"}}]'
        echo '[{"event":"app.started","params":{"appId":"a1"}}]'
        read command
        echo '[{"id":1,"result":{"code":0,"message":"ok"}}]'
        sleep 30
        """#

    private func attachConfiguration(_ harness: Harness) -> RunConfiguration {
        var launch = FlutterLaunch(workingDirectory: harness.project.path)
        launch.attaches = true
        return RunConfiguration(name: "main · attach", source: .stack(.flutter), kind: .flutter(launch))
    }

    @Test func anAttachedRunReloadsReadsTheLogAndLetsGoOnStop() async {
        let harness = Harness()
        harness.tools.scripts = ["flutter attach": attachDaemon]
        let run = harness.runs.start(
            attachConfiguration(harness), of: harness.project, on: device(.simulator, platform: .ios))
        #expect(await eventually { run.canReload })
        #expect(run.state == .running)
        #expect(harness.tools.calls.first == "flutter attach --machine -d SERIAL --debug")

        await run.reload(fullRestart: false)
        #expect(run.reloadMessage?.hasPrefix("Reloaded in") == true)

        await harness.runs.stop(run)
        #expect(run.state == .stopped(exitCode: nil))
        #expect(texts(run).contains("Waiting for a connection from Flutter on Test Device..."))
        #expect(texts(run).contains("flutter: hi"))
        #expect(!run.canReload)
    }

    @Test func anAttachThatFindsNoAppFailsWithItsReason() async {
        let harness = Harness()
        harness.tools.scripts = ["flutter attach": "echo 'No Flutter app is running.'; exit 1"]
        let run = harness.runs.start(
            attachConfiguration(harness), of: harness.project, on: device(.simulator, platform: .ios))
        #expect(await harness.finished(run) == .failed(message: "sh exited with code 1.", exitCode: 1))
        #expect(texts(run).contains("No Flutter app is running."))
    }

    private let notFound = #"echo "No supported devices found with name or id matching 'SERIAL'."; exit 1"#

    @Test func extraArgumentsEndFlutterRun() async {
        let harness = Harness()
        let launch = FlutterLaunch(workingDirectory: harness.project.path, arguments: ["--from-launch"])
        let configuration = RunConfiguration(name: "main", source: .stack(.flutter), kind: .flutter(launch))
        _ = harness.runs.setExtraArguments(#"--dart-define="A=b c""#, for: configuration, of: harness.project)
        let run = harness.runs.start(configuration, of: harness.project, on: device(.simulator, platform: .ios))
        _ = await harness.finished(run)
        #expect(harness.tools.calls == [
            "flutter run --machine -d SERIAL --debug --from-launch --dart-define=A=b c",
        ])
    }

    private func finishedRun(_ script: String, connection: Device.Connection) async -> (Run, Harness) {
        let harness = Harness()
        harness.tools.scripts = ["flutter run": script]
        let launch = FlutterLaunch(workingDirectory: harness.project.path)
        let configuration = RunConfiguration(name: "main", source: .stack(.flutter), kind: .flutter(launch))
        let phone = Device(
            id: "SERIAL:\(connection.rawValue)", toolID: "SERIAL", name: "Phone", platform: .ios, kind: .physical,
            connection: connection, state: .connected)
        let run = harness.runs.start(configuration, of: harness.project, on: phone)
        _ = await harness.finished(run)
        return (run, harness)
    }

    @Test func aWifiDeviceNotFoundIsSearchedForAgainForLonger() async {
        let script = #"case "$*" in *--device-timeout=30*) exit 0 ;; esac; "# + notFound
        let (run, harness) = await finishedRun(script, connection: .wifi)
        #expect(run.state == .stopped(exitCode: 0))
        #expect(harness.tools.calls == [
            "flutter run --machine -d SERIAL --debug",
            "flutter run --machine --device-timeout=30 -d SERIAL --debug",
        ])
    }

    @Test func aDeviceThatStaysUnfoundFailsSayingWhatToDo() async {
        let (run, harness) = await finishedRun(notFound, connection: .wifi)
        #expect(harness.tools.calls.count == 2)
        #expect(run.state.failureMessage?.contains("connect it by cable") == true)
    }

    @Test func aCabledDeviceAndOtherFailuresAreNotRetried() async {
        let (cabled, first) = await finishedRun(notFound, connection: .usb)
        #expect(first.tools.calls.count == 1)
        #expect(cabled.state.failureMessage?.hasPrefix("Flutter did not find “Phone”.") == true)

        let (broken, second) = await finishedRun("echo 'Gradle failed'; exit 1", connection: .wifi)
        #expect(second.tools.calls.count == 1)
        #expect(broken.state.failureMessage == "sh exited with code 1.")
    }
}

@MainActor
struct NativeRunTests {
    private let metadata = #"{"applicationId": "com.example.app.dev", "variantName": "devDebug"}"#

    @Test func androidInstallsLaunchesAndFollowsTheNewProcess() async {
        let harness = Harness(["app/build/outputs/apk/dev/debug/output-metadata.json": metadata])
        harness.tools.answers = [
            "resolve-activity": "priority=0\ncom.example.app.dev/.MainActivity\n",
            "am start": "Starting: Intent\n",
            "pidof": "4242\n",
        ]
        harness.tools.scripts = ["logcat": "echo from logcat; sleep 30", "installDevDebug": "echo $ANDROID_SERIAL"]
        let configuration = RunConfiguration(
            name: "app", source: .stack(.android), kind: .android(module: "app", variant: "devDebug"))
        let run = harness.runs.start(configuration, of: harness.project, on: device(.emulator, platform: .android))
        #expect(await eventually { texts(run).contains("from logcat") })
        #expect(run.state == .running)
        #expect(texts(run).contains("SERIAL"))
        #expect(harness.tools.calls.contains("adb -s SERIAL logcat -v threadtime --pid=4242"))
        await harness.runs.stop(run)
        #expect(run.state == .stopped(exitCode: nil))
    }

    @Test func extraArgumentsEndTheBuildCommandOfNativeRuns() async {
        let harness = Harness()
        harness.tools.scripts = ["installDevDebug": "exit 1", "xcodebuild": "exit 1"]
        let android = RunConfiguration(
            name: "app", source: .stack(.android), kind: .android(module: "app", variant: "devDebug"))
        let ios = RunConfiguration(
            name: "App", source: .stack(.ios),
            kind: .ios(root: harness.project.path, container: "App.xcodeproj", scheme: "App", configuration: "Debug"))
        for (configuration, platform) in [(android, Device.Platform.android), (ios, .ios)] {
            _ = harness.runs.setExtraArguments("--offline -quiet", for: configuration, of: harness.project)
            let run = harness.runs.start(configuration, of: harness.project, on: device(.emulator, platform: platform))
            _ = await harness.finished(run)
            #expect(harness.tools.calls.last?.hasSuffix(" --offline -quiet") == true)
        }
    }

    @Test func androidFailsWhenAmStartReportsAnError() async {
        let harness = Harness(["app/build/outputs/apk/dev/debug/output-metadata.json": metadata])
        harness.tools.answers = [
            "resolve-activity": "com.example.app.dev/.MainActivity\n",
            "am start": "Error: Activity class does not exist.\n",
        ]
        let configuration = RunConfiguration(
            name: "app", source: .stack(.android), kind: .android(module: "app", variant: "devDebug"))
        let run = harness.runs.start(configuration, of: harness.project, on: device(.emulator, platform: .android))
        guard case .failed = await harness.finished(run) else {
            Issue.record("Expected a failure")
            return
        }
    }

    private func iosRun(_ harness: Harness, on kind: Device.Kind) -> Run {
        let configuration = RunConfiguration(
            name: "App", source: .stack(.ios),
            kind: .ios(root: harness.project.path, container: "App.xcodeproj", scheme: "App", configuration: "Debug"))
        return harness.runs.start(configuration, of: harness.project, on: device(kind, platform: .ios))
    }

    private func builtApp(_ harness: Harness, sdk: String) {
        let plist = """
            <?xml version="1.0" encoding="UTF-8"?>
            <plist version="1.0"><dict><key>CFBundleIdentifier</key><string>com.example.App</string></dict></plist>
            """
        harness.data.write(
            plist, to: "derived/\(harness.project.id.uuidString)/Build/Products/Debug-\(sdk)/App.app/Info.plist")
    }

    @Test(arguments: [(Device.Kind.simulator, "iphonesimulator"), (.physical, "iphoneos")])
    func iosBuildsInstallsAndLaunches(kind: Device.Kind, sdk: String) async {
        let harness = Harness()
        builtApp(harness, sdk: sdk)
        harness.tools.scripts = ["launch": "echo app output"]
        let run = iosRun(harness, on: kind)
        #expect(await harness.finished(run) == .stopped(exitCode: 0))
        #expect(texts(run).contains("app output"))
        let steps = harness.tools.calls.map { $0.split(separator: " ").prefix(3).joined(separator: " ") }
        #expect(steps == (kind == .simulator
            ? ["xcodebuild -project App.xcodeproj", "xcrun simctl install", "xcrun simctl launch"]
            : ["xcodebuild -project App.xcodeproj", "xcrun devicectl device", "xcrun devicectl device"]))
        #expect(harness.tools.calls.last?.hasSuffix("SERIAL com.example.App") == true)
    }

    @Test func iosBuildFailureFailsTheRun() async {
        let harness = Harness()
        harness.tools.scripts = ["xcodebuild": "echo 'x: error: boom'; exit 65"]
        let run = iosRun(harness, on: .simulator)
        guard case let .failed(_, code) = await harness.finished(run) else {
            Issue.record("Expected a failure")
            return
        }
        #expect(code == 65)
        #expect(harness.tools.calls.count == 1)
    }
}

private struct FixedDevices: DeviceSource {
    let title = "Fixed"
    let found: [Device]

    func devices() async -> Result<[Device], ToolError> { .success(found) }
}

@MainActor
struct RunsViewModelTests {
    private let launch = RunConfiguration(
        name: "main", source: .stack(.flutter), kind: .flutter(FlutterLaunch(workingDirectory: "/tmp")))

    private func model(_ harness: Harness) -> RunsViewModel {
        let phones = [device(.simulator, platform: .ios)]
        harness.tools.scripts = ["flutter run": "sleep 30"]
        return RunsViewModel(
            repository: harness.runs,
            devices: DeviceRepository(sources: [FixedDevices(found: phones)], directory: harness.data.url),
            memory: RunDeviceRepository(directory: harness.data.url),
            logs: harness.logs, navigation: WindowNavigation(),
            lastRun: LastRunRepository(directory: harness.data.url))
    }

    private func menu(_ harness: Harness, _ runsModel: RunsViewModel) -> MenuViewModel {
        let devices = DeviceRepository(sources: [FixedDevices(found: [])], directory: harness.data.url)
        let service = VirtualDeviceService(tools: harness.tools, runner: ProcessRunner(), logDirectory: harness.data.url)
        return MenuViewModel(sources: .init(
            runs: harness.runs, runsModel: runsModel, devices: devices,
            deviceActions: DeviceActionsViewModel(service: service, repository: devices),
            recordings: RecordingRepository(tools: harness.tools, runner: ProcessRunner()),
            lastRun: LastRunRepository(directory: harness.data.url),
            projects: ProjectsViewModel(
                repository: ProjectRepository(directory: harness.data.url),
                flutter: FlutterSDKService(tools: harness.tools),
                detection: OptionDetectionService(tools: harness.tools), environment: { [:] }),
            navigation: WindowNavigation()))
    }

    @Test func theMenuIconFollowsTheRunsAndRemembersTheLastOne() async {
        let harness = Harness()
        let runsModel = model(harness)
        let menu = menu(harness, runsModel)
        #expect(menu.icon == .idle)
        await runsModel.play(harness.command("exit 3"), of: harness.project)
        #expect(menu.icon == .starting)
        let failed = harness.runs.runs[0]
        _ = await harness.finished(failed)
        #expect(menu.icon == .failed)
        #expect(menu.failedRuns.count == 1)
        menu.showLog(of: failed)
        #expect(menu.icon == .idle)
        #expect(menu.failedRuns.isEmpty)
        #expect(LastRunRepository(directory: harness.data.url).last?.title.hasSuffix("cmd") == true)

        await runsModel.play(harness.command("sleep 30"), of: harness.project)
        #expect(await eventually { menu.icon == .running })
        await harness.runs.stopAll()
        #expect(menu.icon == .idle)
    }

    @Test func playRestartsAndStartNewRunWarnsAboutTheSameDevice() async {
        let harness = Harness()
        let model = model(harness)
        await model.play(launch, of: harness.project)
        #expect(model.compatibleDevices.map(\.id) == ["d"])
        #expect(model.replacementWarning == nil)
        await model.confirm(asNew: false)
        #expect(model.runs.count == 1)

        await model.startAnother(launch, of: harness.project)
        #expect(model.selectedDeviceID == "d")
        #expect(model.runOnSelectedDevice != nil)
        #expect(model.replacementWarning != nil)
        await model.confirm(asNew: true)
        #expect(model.runs.count == 2)

        // The primary action replaces the newest Run instead of adding one.
        let newest = model.runs.last?.id
        await model.play(launch, of: harness.project)
        #expect(model.runs.count == 2)
        #expect(model.runs.last?.id != newest)
        await harness.runs.stopAll()
    }

    @Test func startingARunMarksItsDeviceAsUsed() async {
        let tasks = #"{"tasks":[{"label":"hello","type":"shell","command":"sleep 30"}]}"#
        let harness = Harness([".vscode/tasks.json": tasks])
        let phone = device(.simulator, platform: .ios)
        let devices = DeviceRepository(sources: [FixedDevices(found: [phone])], directory: harness.data.url)
        let runsModel = RunsViewModel(
            repository: harness.runs, devices: devices, memory: RunDeviceRepository(directory: harness.data.url),
            logs: harness.logs, navigation: WindowNavigation(),
            lastRun: LastRunRepository(directory: harness.data.url))
        let projects = ProjectRepository(directory: harness.data.url)
        _ = projects.add(path: harness.project.path)
        let project = projects.projects[0]
        let configuration = RunConfigurationBuilder.configurations(for: project, environment: [:])[0]

        #expect(devices.lastUsed[phone.id] == nil)
        runsModel.begin(configuration, of: project, on: phone)
        #expect(devices.lastUsed[phone.id] != nil)
        await harness.runs.stopAll()
    }

    @Test func aRunWithoutADeviceMarksNothing() async {
        let tasks = #"{"tasks":[{"label":"hello","type":"shell","command":"sleep 30"}]}"#
        let harness = Harness([".vscode/tasks.json": tasks])
        let devices = DeviceRepository(sources: [FixedDevices(found: [])], directory: harness.data.url)
        let runsModel = RunsViewModel(
            repository: harness.runs, devices: devices, memory: RunDeviceRepository(directory: harness.data.url),
            logs: harness.logs, navigation: WindowNavigation(),
            lastRun: LastRunRepository(directory: harness.data.url))
        let projects = ProjectRepository(directory: harness.data.url)
        _ = projects.add(path: harness.project.path)
        let project = projects.projects[0]
        let configuration = RunConfigurationBuilder.configurations(for: project, environment: [:])[0]

        runsModel.begin(configuration, of: project, on: nil)
        #expect(devices.lastUsed.isEmpty)
        await harness.runs.stopAll()
    }

    @Test func runAgainStartsTheLastConfiguration() async {
        let tasks = #"{"tasks":[{"label":"hello","type":"shell","command":"sleep 30"}]}"#
        let harness = Harness([".vscode/tasks.json": tasks])
        let runsModel = model(harness)
        let projects = ProjectRepository(directory: harness.data.url)
        _ = projects.add(path: harness.project.path)
        let project = projects.projects[0]
        let configuration = RunConfigurationBuilder.configurations(for: project, environment: [:])[0]
        runsModel.begin(configuration, of: project, on: nil)
        await harness.runs.stopAll()

        let reopened = self.menu(harness, runsModel)
        #expect(await reopened.runAgain())
        #expect(reopened.activeRuns.count == 1)
        #expect(reopened.lastRun?.title.hasSuffix("hello") == true)
        await harness.runs.stopAll()
    }

    @Test func aCommandStartsWithoutAChooser() async {
        let harness = Harness()
        let model = model(harness)
        await model.play(harness.command("true"), of: harness.project)
        #expect(model.choice == nil)
        #expect(model.runs.count == 1)
        await model.runs.first?.task?.value
    }
}

@MainActor
struct DeviceLogTests {
    private func device(_ platform: Device.Platform, _ kind: Device.Kind) -> Device {
        Device(id: "d", toolID: "ID", name: "Phone", platform: platform, kind: kind, state: .booted)
    }

    private func repository(_ tools: FakeTools) -> (DeviceLogRepository, LogRepository) {
        let logs = LogRepository(settings: SettingsRepository(directory: TemporaryFolder().url))
        let driver = DeviceLogDriver(tools: tools, pollInterval: .milliseconds(50))
        return (DeviceLogRepository(logs: logs, runner: ProcessRunner(), driver: driver), logs)
    }

    private func lines(_ stream: LogStream) -> [String] { stream.buffer.lines.map(\.text) }

    @Test func wholeDeviceLogsAreNotOfferedForAPhysicalIPhone() {
        #expect(!DeviceLogSource.wholeDevice.isAvailable(on: device(.ios, .physical)))
        #expect(DeviceLogSource.app(id: "a", name: "A").isAvailable(on: device(.ios, .physical)))
        #expect(DeviceLogSource.wholeDevice.isAvailable(on: device(.android, .physical)))
        #expect(DeviceLogSource.wholeDevice.isAvailable(on: device(.ios, .simulator)))
    }

    @Test func androidAppLogsFollowARestartedApp() async throws {
        let tools = FakeTools()
        tools.answers = ["pidof": "11\n"]
        tools.scripts = ["--pid=11": "echo first; sleep 30", "--pid=22": "echo second; sleep 30"]
        let (logsRepository, logs) = repository(tools)
        let stream = logsRepository.open(.app(id: "com.a", name: "A"), on: device(.android, .emulator))
        #expect(await eventually { lines(stream).contains("first") })
        tools.answers = ["pidof": "22\n"]
        #expect(await eventually { lines(stream).contains("second") })
        await logs.close(stream.id)
        #expect(logs.streams.isEmpty)
        #expect(!logsRepository.isStreaming)
    }

    @Test func theSameSourceIsNotOpenedTwice() async {
        let tools = FakeTools()
        tools.scripts = ["logcat": "sleep 30"]
        let (logsRepository, logs) = repository(tools)
        let first = logsRepository.open(.wholeDevice, on: device(.android, .emulator))
        let second = logsRepository.open(.wholeDevice, on: device(.android, .emulator))
        #expect(first.id == second.id)
        #expect(logs.streams.count == 1)
        await logsRepository.stopAll()
        #expect(first.isStopped)
    }
}
