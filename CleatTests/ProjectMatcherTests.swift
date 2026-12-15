import Foundation
import Testing
@testable import Cleat

struct ProjectMatcherTests {
    private let app = Project(path: "/work/app", stacks: [.flutter])
    private let nested = Project(path: "/work/app/packages/ui", stacks: [.flutter])
    private let other = Project(path: "/work/other", stacks: [.ios])
    private var all: [Project] { [app, nested, other] }

    private func name(_ result: Result<Project, AgentError>) -> String? {
        try? result.get().name
    }

    @Test func aNameMatchesIgnoringCase() {
        #expect(name(ProjectMatcher.resolve(all, query: "OTHER", workingFolder: nil)) == "other")
    }

    @Test func anIdAndAFolderMatch() {
        #expect(name(ProjectMatcher.resolve(all, query: other.id.uuidString, workingFolder: nil)) == "other")
        #expect(name(ProjectMatcher.resolve(all, query: "/work/app/", workingFolder: nil)) == "app")
    }

    @Test func theWorkingFolderPicksTheDeepestProject() {
        #expect(name(ProjectMatcher.resolve(all, query: nil, workingFolder: "/work/app/packages/ui/lib")) == "ui")
        #expect(name(ProjectMatcher.resolve(all, query: nil, workingFolder: "/work/app/lib")) == "app")
    }

    @Test func aSiblingFolderWithTheSamePrefixIsNotInside() {
        #expect(ProjectMatcher.containing(all, folder: "/work/application") == nil)
    }

    @Test func noMatchIsAUsageErrorListingTheProjects() throws {
        let result = ProjectMatcher.resolve(all, query: "nada", workingFolder: nil)
        guard case let .failure(error) = result else {
            Issue.record("expected a failure")
            return
        }
        #expect(error.code == .usage)
        #expect(error.message.contains("app"))
        #expect(error.next == "cleat projects")
    }

    @Test func twoProjectsWithTheSameNameAskForTheFolder() {
        let twin = Project(path: "/else/app", stacks: [])
        let result = ProjectMatcher.resolve([app, twin], query: "app", workingFolder: nil)
        guard case let .failure(error) = result else {
            Issue.record("expected a failure")
            return
        }
        #expect(error.message.contains("More than one"))
    }

    @Test func noProjectsAndNoFolderSaysSo() {
        let result = ProjectMatcher.resolve([], query: nil, workingFolder: nil)
        guard case let .failure(error) = result else {
            Issue.record("expected a failure")
            return
        }
        #expect(error.message.contains("No Project is added yet"))
    }
}
