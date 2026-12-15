import Foundation
import Testing
@testable import Cleat

struct DoctorChecksTests {
    private func settings(_ paths: [ToolKind: String]) -> AppSettings {
        var settings = AppSettings()
        settings.toolPaths = paths
        return settings
    }

    @Test func aFlutterProjectNeedsFlutterAndXcode() {
        let project = Project(path: "/p", stacks: [.flutter])
        #expect(DoctorChecks.requiredTools(for: project) == [.flutter, .xcodeDeveloper])
    }

    @Test func anAndroidProjectNeedsTheSDKAdbAndJDK() {
        #expect(DoctorChecks.requiredTools(for: Project(path: "/p", stacks: [.android])) == [.androidSDK, .adb, .jdk])
    }

    @Test func noProjectRequiresNothing() {
        #expect(DoctorChecks.requiredTools(for: nil).isEmpty)
    }

    @Test func aMissingRequiredToolIsAHandoffToSettings() throws {
        let project = Project(path: "/p", stacks: [.ios])
        let checks = DoctorChecks.tools(settings([:]), project: project, exists: { _ in true })
        let handoff = try #require(DoctorChecks.firstHandoff(checks))
        #expect(handoff.where == "Cleat › Settings › Tool Paths")
        #expect(handoff.then == "cleat doctor")
        #expect(handoff.why.contains("Xcode"))
    }

    @Test func aMissingToolTheProjectDoesNotNeedIsNoHandoff() {
        let project = Project(path: "/p", stacks: [.ios])
        let checks = DoctorChecks.tools(settings([.xcodeDeveloper: "/x"]), project: project, exists: { _ in true })
        #expect(DoctorChecks.firstHandoff(checks) == nil)
        #expect(checks.contains { !$0.ok && !$0.isRequired })
    }

    @Test func aPathThatIsGoneFails() throws {
        let project = Project(path: "/p", stacks: [.ios])
        let checks = DoctorChecks.tools(settings([.xcodeDeveloper: "/gone"]), project: project, exists: { _ in false })
        let xcode = try #require(checks.first { $0.name == ToolKind.xcodeDeveloper.title })
        #expect(!xcode.ok)
        #expect(xcode.detail.contains("not there any more"))
    }
}
