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

    @Test func aNameAnIdOrAFolderMatches() {
        #expect(name(ProjectMatcher.resolve(all, query: "OTHER", workingFolder: nil)) == "other")
        #expect(name(ProjectMatcher.resolve(all, query: other.id.uuidString, workingFolder: nil)) == "other")
        #expect(name(ProjectMatcher.resolve(all, query: "/work/app/", workingFolder: nil)) == "app")
    }

    @Test func theWorkingFolderPicksTheDeepestProjectItIsInside() {
        #expect(name(ProjectMatcher.resolve(all, query: nil, workingFolder: "/work/app/packages/ui/lib")) == "ui")
        #expect(ProjectMatcher.containing(all, folder: "/work/application") == nil)
    }

    @Test func noMatchIsAUsageErrorListingTheProjects() {
        guard case let .failure(error) = ProjectMatcher.resolve(all, query: "nada", workingFolder: nil) else {
            Issue.record("expected a failure")
            return
        }
        #expect(error.code == .usage && error.message.contains("app") && error.next == "cleat projects")
    }
}
