import Foundation
import Testing
@testable import Cleat

private func launch(_ name: String, _ arguments: [String], source: RunConfiguration.Source = .launch) -> RunConfiguration {
    var flutter = FlutterLaunch(workingDirectory: "/w")
    flutter.arguments = arguments
    return RunConfiguration(name: name, source: source, kind: .flutter(flutter))
}

private func android(_ variant: String) -> RunConfiguration {
    RunConfiguration(name: variant, source: .stack(.android), kind: .android(module: "app", variant: variant))
}

struct BuildModeArgumentTests {
    @Test(arguments: [
        (["--profile", "--flavor", "alpha"], FlutterLaunch.Mode.profile, "alpha" as String?),
        (["--release", "--flavor=prod"], .release, "prod"),
        (["--debug"], .debug, nil),
    ])
    func aWrittenModeReplacesOurs(arguments: [String], mode: FlutterLaunch.Mode, flavor: String?) {
        var flutter = FlutterLaunch(workingDirectory: "/w")
        flutter.arguments = arguments
        #expect(flutter.commandArguments(deviceID: nil) == ["run", "--machine"] + arguments)
        #expect(flutter.effectiveMode == mode && flutter.effectiveFlavor == flavor)
    }

    @Test func aDerivedFlutterRecipeAlsoBuildsInProfileAndRelease() {
        let derived = launch("main", [], source: .stack(.flutter))
        #expect(derived.modeVariants.map(\.name) == ["main", "main · profile", "main · release"])
        #expect(derived.modeVariants.last?.commandPreview(extraArguments: "-v") == "flutter run --release -v")
        #expect(launch("Debug", []).modeVariants.count == 1)
    }
}

struct RunComposerTests {
    private let configurations = [
        launch("Debug Alpha", ["--flavor", "alpha"]),
        launch("Debug Prod", ["--flavor", "prod"]),
        launch("Golden", ["--update-goldens"]),
        launch("Profile Alpha", ["--profile", "--flavor", "alpha"]),
        launch("Profile Prod", ["--profile", "--flavor", "prod"]),
    ]

    @Test func pickingOneChoiceKeepsTheOthers() throws {
        var composer = try #require(RunComposer(configurations: configurations, selected: nil))
        #expect(composer.selected.name == "Debug Alpha")
        #expect(composer.values(.mode) == ["Debug", "Profile"])
        #expect(composer.values(.flavor) == ["alpha", "prod", ""])
        for (value, axis, expected) in [
            ("prod", RunComposer.Axis.flavor, "Debug Prod"), ("Profile", .mode, "Profile Prod"),
            ("alpha", .flavor, "Profile Alpha"), ("", .flavor, "Golden"),
        ] {
            let id = composer.picking(value, on: axis)
            composer = try #require(RunComposer(configurations: configurations, selected: id))
            #expect(composer.selected.name == expected)
        }
    }

    @Test func attachIsOneMoreModeOfTheSameApp() throws {
        let derived = launch("main", [], source: .stack(.flutter))
        let composer = try #require(RunComposer(configurations: derived.composableVariants, selected: nil))
        #expect(composer.values(.mode) == ["Debug", "Profile", "Release", "Attach"])
        let id = composer.picking("Attach", on: .mode)
        #expect(RunComposer(configurations: derived.composableVariants, selected: id)?.selected.name == "main · attach")
    }

    @Test func androidVariantsSplitIntoModeAndFlavorAndCommandsStayOutside() throws {
        let command = RunConfiguration(name: "gen", source: .tasks, kind: .tasksOnly)
        let composer = try #require(RunComposer(
            configurations: [command, android("alphaDebug"), android("alphaRelease"), android("prodDebug")],
            selected: nil))
        #expect(composer.candidates.count == 3)
        #expect(composer.values(.mode) == ["Debug", "Release"] && composer.values(.flavor) == ["alpha", "prod"])
        #expect(RunComposer(configurations: [command], selected: nil) == nil)
    }
}

@MainActor
struct RecentRunsTests {
    @Test func keepsOnePerRunConfigurationNewestFirst() {
        let folder = TemporaryFolder()
        let repository = LastRunRepository(directory: folder.url)
        let project = UUID()
        for id in ["a", "b", "a"] {
            repository.remember(.init(projectID: project, configurationID: id, title: id))
        }
        #expect(LastRunRepository(directory: folder.url).recent.map(\.configurationID) == ["a", "b"])
    }
}
