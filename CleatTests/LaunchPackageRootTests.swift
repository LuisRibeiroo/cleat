import Foundation
import Testing
@testable import Cleat

/// A Flutter app in a subfolder runs from its own folder, as the Dart extension does.
struct LaunchPackageRootTests {
    private let resolver = VariableResolver(workspace: "/w", environment: [:])

    private func launch(_ entry: String, pubspecs: Set<String>) -> FlutterLaunch? {
        let json = #"{"configurations":[\#(entry)]}"#
        let file = JSONC.object(from: json) as? [String: Any]
        let translator = LaunchTranslator(
            resolver: resolver, tasks: TaskTranslator(file: [:], resolver: resolver),
            fileExists: { pubspecs.contains($0) })
        guard case let .flutter(launch)? = translator.configurations(file: file).first?.kind else { return nil }
        return launch
    }

    @Test func aProgramInASubfolderRunsFromThePackageFolder() {
        let launch = launch(
            #"{"name":"a","type":"dart","request":"launch","program":"slide/lib/main.dart","args":["--flavor","alpha"]}"#,
            pubspecs: ["/w/slide/pubspec.yaml"])
        #expect(launch?.workingDirectory == "/w/slide")
        #expect(launch?.target == "lib/main.dart")
        #expect(launch?.arguments == ["--flavor", "alpha"])
    }

    @Test func aWorkspaceVariableInTheProgramIsHandledToo() {
        let launch = launch(
            #"{"name":"a","type":"dart","request":"launch","program":"${workspaceFolder}/slide/lib/main.dart"}"#,
            pubspecs: ["/w/slide/pubspec.yaml"])
        #expect(launch?.workingDirectory == "/w/slide")
        #expect(launch?.target == "lib/main.dart")
    }

    @Test func aPubspecAtTheRootChangesNothing() {
        let launch = launch(
            #"{"name":"a","type":"dart","request":"launch","program":"lib/main.dart"}"#,
            pubspecs: ["/w/pubspec.yaml"])
        #expect(launch?.workingDirectory == "/w")
        #expect(launch?.target == "lib/main.dart")
    }

    @Test func anExplicitCwdIsKept() {
        let launch = launch(
            #"{"name":"a","type":"dart","request":"launch","cwd":"app","program":"slide/lib/main.dart"}"#,
            pubspecs: ["/w/slide/pubspec.yaml"])
        #expect(launch?.workingDirectory == "/w/app")
        #expect(launch?.target == "slide/lib/main.dart")
    }

    @Test func withoutAnyPubspecTheProjectRootStays() {
        let launch = launch(
            #"{"name":"a","type":"dart","request":"launch","program":"slide/lib/main.dart"}"#, pubspecs: [])
        #expect(launch?.workingDirectory == "/w")
        #expect(launch?.target == "slide/lib/main.dart")
    }

    @Test func aPubspecOutsideTheWorkspaceIsNotUsed() {
        let launch = launch(
            #"{"name":"a","type":"dart","request":"launch","program":"lib/main.dart"}"#,
            pubspecs: ["/pubspec.yaml"])
        #expect(launch?.workingDirectory == "/w")
    }
}
