import Foundation
import Testing
@testable import Cleat

// MARK: Parsing (critical: a tool's output)

struct WorktreeParsingTests {
    private let sample = """
    worktree /Users/x/app
    HEAD 73c3825dfab53765f081f8994eb44c1a8d0ac876
    branch refs/heads/main

    worktree /Users/x/.cursor/worktrees/app/6xys
    HEAD 2e12cb38e2bdfbc555fac6f3430b64088ddc87b9
    branch refs/heads/release/4.4.0

    worktree /Users/x/app/.claude/worktrees/nifty
    HEAD 67adf7ffb330e70226e59cea2d9b0e88c3c1f936
    detached

    worktree /tmp/gone
    HEAD 1ab8d2cb5fe6d9a09d2155f14a2bc572d2c3b3c1
    branch refs/heads/chore/x
    prunable gitdir file points to non-existent location

    worktree /srv/with space/app
    HEAD 0123456789abcdef0123456789abcdef01234567
    branch refs/heads/a
    locked reason: on a usb drive

    """

    @Test func readsEveryKindOfWorktree() {
        let found = Worktree.parse(sample)
        #expect(found.map(\.path) == [
            "/Users/x/app", "/Users/x/.cursor/worktrees/app/6xys", "/Users/x/app/.claude/worktrees/nifty",
            "/tmp/gone", "/srv/with space/app",
        ])
        #expect(found.map(\.branch) == ["main", "release/4.4.0", nil, "chore/x", "a"])
        #expect(found[2].isDetached && found[2].name == "detached 67adf7f")
        #expect(found[3].isPrunable && !found[3].isLocked)
        #expect(found[4].isLocked && !found[4].isPrunable && found[4].name == "a")
        #expect(found[0].head == "73c3825dfab53765f081f8994eb44c1a8d0ac876")
    }

    @Test func aBareRepositoryAndBranchesOutsideHeads() {
        let found = Worktree.parse("worktree /srv/repo.git\nbare\n\nworktree /w\nHEAD abc\nbranch refs/remotes/origin/x\n")
        #expect(found.count == 2)
        #expect(found[0].isBare && found[0].branch == nil && found[0].name == "repo.git")
        #expect(found[1].branch == "remotes/origin/x")
    }

    @Test(arguments: ["", "\n", "\n\n\n", "HEAD abc\nbranch refs/heads/x\n", "worktree \n"])
    func nothingToReadIsNoWorktree(text: String) {
        #expect(Worktree.parse(text).isEmpty)
    }

    @Test func toleratesWindowsLineEndingsNewKeysAndMissingBlankLines() {
        let text = "worktree /a\r\nHEAD 1\r\nbranch refs/heads/x\r\nfuture-key some value\r\nworktree /b\r\nHEAD 2\r\ndetached"
        let found = Worktree.parse(text)
        #expect(found.map(\.path) == ["/a", "/b"])
        #expect(found[0].branch == "x" && found[1].isDetached)
    }

    @Test func aFolderNameIsTheLastResort() {
        #expect(Worktree(path: "/a/b/c").name == "c")
    }
}

// MARK: Which can run, and where

struct WorktreeFolderTests {
    private func all() -> [Worktree] {
        Worktree.parse("""
        worktree /repo
        HEAD 1
        branch refs/heads/main

        worktree /elsewhere/wt
        HEAD 2
        branch refs/heads/feature

        worktree /repo/.claude/worktrees/gone
        HEAD 3
        prunable x

        worktree /repo.git
        bare
        """)
    }

    @Test func leavesOutWhatCannotRunAndKeepsTheOrder() {
        let found = Worktree.runnable(all(), forFolder: "/repo", exists: { !$0.contains("gone") })
        #expect(found.map(\.path) == ["/repo", "/elsewhere/wt"])
    }

    @Test func aFolderInsideTheRepositoryIsGivenInsideEachWorktree() {
        let found = Worktree.runnable(all(), forFolder: "/repo/packages/ui", exists: { $0 != "/elsewhere/wt/packages/ui" })
        // The branch that lacks the folder is left out: there is nothing to run there.
        #expect(found.map(\.path) == ["/repo/packages/ui"])
        let both = Worktree.runnable(all(), forFolder: "/repo/packages/ui", exists: { _ in true })
        #expect(both.map(\.path) == ["/repo/packages/ui", "/elsewhere/wt/packages/ui"])
    }

    @Test func aFolderInNoWorktreeHasNone() {
        #expect(Worktree.runnable(all(), forFolder: "/other", exists: { _ in true }).isEmpty)
        #expect(Worktree.runnable([], forFolder: "/repo", exists: { _ in true }).isEmpty)
    }

    @Test func theDeepestWorktreeOwnsTheFolder() {
        let nested = Worktree.parse("worktree /repo\nHEAD 1\nbranch refs/heads/a\n\nworktree /repo/.wt/x\nHEAD 2\nbranch refs/heads/b\n")
        let found = Worktree.runnable(nested, forFolder: "/repo/.wt/x/app", exists: { _ in true })
        #expect(found.map(\.path) == ["/repo/app", "/repo/.wt/x/app"])
    }

    @Test func missingFilesAreThoseOnlyTheProjectFolderHas() {
        let present: Set<String> = ["/main/.env", "/main/android/local.properties", "/wt/android/local.properties"]
        let missing = WorktreeGaps.missing(in: "/wt", from: "/main", exists: { present.contains($0) })
        #expect(missing == [".env"])
        #expect(WorktreeGaps.missing(in: "/main", from: "/main", exists: { _ in true }).isEmpty)
    }
}

// MARK: With git itself

@MainActor
struct WorktreeGitTests {
    /// A repository with `feature` checked out in a second folder, and a detached one beside them.
    private struct Repository {
        let folder = TemporaryFolder(["lib/main.dart": "void main() {}\n"])
        var main: String { folder.path + "/app" }
        var feature: String { folder.path + "/feature" }

        init() {
            try? FileManager.default.createDirectory(atPath: main, withIntermediateDirectories: true)
            try? FileManager.default.createDirectory(atPath: main + "/lib", withIntermediateDirectories: true)
            try? "x\n".write(toFile: main + "/file.txt", atomically: true, encoding: .utf8)
            try? "dependencies:\n  flutter:\n    sdk: flutter\n".write(toFile: main + "/pubspec.yaml", atomically: true, encoding: .utf8)
            try? "".write(toFile: main + "/lib/main.dart", atomically: true, encoding: .utf8)
            git(["init", "-q", "-b", "main"], in: main)
            git(["add", "."], in: main)
            git(["commit", "-q", "-m", "first"], in: main)
            git(["worktree", "add", "-q", "-b", "feature/x", feature], in: main)
        }
    }

    @Test func listsTheWorktreesOfARepositoryFromAnyOfItsFolders() async throws {
        let repository = Repository()
        let service = GitWorktreeService()
        for folder in [repository.main, repository.feature] {
            let found = try await service.worktrees(containing: folder).get()
            #expect(found.count == 2)
            #expect(found.map(\.branch) == ["main", "feature/x"])
        }
    }

    @Test func aFolderOutsideARepositoryHasNoWorktrees() async throws {
        let plain = TemporaryFolder()
        #expect(try await GitWorktreeService().worktrees(containing: plain.path).get().isEmpty)
    }

    @Test func gitThatCannotStartIsAFailureNotAnEmptyList() async {
        let service = GitWorktreeService(executable: "/nonexistent/git")
        guard case .failure = await service.worktrees(containing: "/tmp") else {
            Issue.record("expected a failure")
            return
        }
    }

    @Test func theUserWalksFromOneWorktreeToAnotherAndBack() async throws {
        let repository = Repository()
        let worktrees = WorktreeRepository()
        // The folder added is under /var, a link to /private/var, where git says the worktrees are.
        let project = Project(path: repository.main)
        let viaLink = project

        await worktrees.refresh(viaLink)
        #expect(worktrees.worktrees(of: project.id).count == 2)

        let own = worktrees.resolve(viaLink)
        #expect(own.root == viaLink.path && !own.isLinkedCheckout && own.branchName == "main")
        #expect(own.checkoutKey == "\(project.id)")

        let feature = try #require(worktrees.worktrees(of: project.id).first { $0.branch == "feature/x" })
        worktrees.pick(feature, for: project.id)
        let linked = worktrees.resolve(viaLink)
        #expect(linked.isLinkedCheckout && linked.branchName == "feature/x")
        #expect(Worktree.normalized(linked.root) == Worktree.normalized(repository.feature))
        #expect(linked.checkoutKey != own.checkoutKey && linked.linkedPath == linked.root)

        // What is remembered per Run Configuration is kept apart for each worktree.
        let configuration = RunConfiguration(name: "main", source: .tasks, kind: .tasksOnly)
        #expect(configuration.memoryKey(in: linked) != configuration.memoryKey(in: own))
        #expect(configuration.memoryKey(in: own) == "\(project.id)|\(configuration.id)")

        // The picked worktree goes away: the Project is back in its own folder.
        git(["worktree", "remove", "--force", repository.feature], in: repository.main)
        await worktrees.refresh(viaLink)
        #expect(worktrees.resolve(viaLink).isLinkedCheckout == false)
        // With one worktree left there is nothing to choose, and no branch is shown.
        #expect(worktrees.worktrees(of: project.id).count == 1 && worktrees.resolve(viaLink).checkout == nil)
    }

    @Test func aProjectAddedFromALinkedWorktreeStaysThere() async throws {
        let repository = Repository()
        let worktrees = WorktreeRepository()
        let project = Project(path: repository.feature)
        await worktrees.refresh(project)
        let own = worktrees.resolve(project)
        #expect(own.root == repository.feature && own.branchName == "feature/x")
        let main = try #require(worktrees.worktrees(of: project.id).first { $0.branch == "main" })
        worktrees.pick(main, for: project.id)
        #expect(Worktree.normalized(worktrees.resolve(project).root) == Worktree.normalized(repository.main))
    }

    @Test func pickingAWorktreeReadsItsFilesAndRunAgainFindsItBack() async throws {
        let repository = Repository()
        // Only the branch has a second entry point.
        try "".write(toFile: repository.feature + "/lib/main_dev.dart", atomically: true, encoding: .utf8)
        let data = TemporaryFolder()
        let projects = ProjectRepository(directory: data.url)
        projects.add(path: repository.main)
        let id = try #require(projects.projects.first?.id)
        let model = ProjectsViewModel(
            repository: projects, flutter: FlutterSDKService(tools: ScriptedTools([:])),
            detection: OptionDetectionService(tools: ScriptedTools([:])), environment: { [:] })

        await model.refreshWorktrees(id)
        await model.load(id)
        #expect(model.configurations(for: id).map(\.name) == ["main"])

        let feature = try #require(model.worktrees.worktrees(of: id).last)
        await model.pick(feature, for: id)
        #expect(model.selected?.branchName == "feature/x")
        #expect(model.configurations(for: id).map(\.name) == ["main", "main_dev"])
        // The other worktree keeps what it read.
        let own = try #require(await model.project(id, checkout: nil))
        #expect(model.configurations(for: own).map(\.name) == ["main"])

        // Run again goes back to the worktree by its folder, until it is gone.
        let again = try #require(await model.project(id, checkout: feature.path))
        #expect(again.branchName == "feature/x" && again.linkedPath == feature.path)
        git(["worktree", "remove", "--force", repository.feature], in: repository.main)
        #expect(await model.project(id, checkout: feature.path) == nil)
    }

    @Test func aRunOfOneWorktreeIsNotTheRunOfAnother() async throws {
        let repository = Repository()
        let folder = TemporaryFolder()
        let environment = AppEnvironment(dataDirectory: folder.url)
        let project = Project(path: repository.main)
        let worktrees = WorktreeRepository()
        await worktrees.refresh(project)
        let main = worktrees.resolve(project)
        worktrees.pick(try #require(worktrees.worktrees(of: project.id).last), for: project.id)
        let feature = worktrees.resolve(project)

        let step = CommandStep(label: "s", line: .shell("sleep 30"), workingDirectory: repository.main)
        let configuration = RunConfiguration(name: "cmd", source: .tasks, kind: .command(step))
        let run = environment.runs.start(configuration, of: main, on: nil)
        #expect(environment.runsModel.activeRun(configuration, of: main)?.id == run.id)
        #expect(environment.runsModel.activeRun(configuration, of: feature) == nil)
        #expect(run.title == "app · cmd · main")

        let other = environment.runs.start(configuration, of: feature, on: nil)
        #expect(environment.runsModel.activeRun(configuration, of: feature)?.id == other.id)
        #expect(other.title == "app · cmd · feature/x")
        await environment.runs.stopAll()
    }
}

// MARK: What is remembered and what is read

struct WorktreeMemoryTests {
    @Test func theProjectSavedIsAlwaysTheFolderAdded() throws {
        var project = Project(path: "/a/app")
        project.checkout = Worktree(path: "/b/other", branch: "x")
        let data = try JSONEncoder().encode(project)
        #expect(!String(decoding: data, as: UTF8.self).contains("other"))
        let decoded = try JSONDecoder().decode(Project.self, from: data)
        #expect(decoded.checkout == nil && decoded.root == "/a/app")
    }

    @Test func lastRunsOfAnOlderVersionStillRead() throws {
        let old = """
        {"projectID":"\(UUID())","configurationID":"c","title":"app · c","deviceID":"d","deviceName":"Phone"}
        """
        #expect(try JSONDecoder().decode(LastRunRepository.LastRun.self, from: Data(old.utf8)).checkout == nil)
    }

    @Test @MainActor func eachWorktreeKeepsItsOwnRecents() {
        let directory = TemporaryFolder()
        let repository = LastRunRepository(directory: directory.url)
        let id = UUID()
        func run(_ checkout: String?) -> LastRunRepository.LastRun {
            .init(projectID: id, configurationID: "c", title: "t", deviceID: nil, deviceName: nil, checkout: checkout)
        }
        repository.remember(run(nil))
        repository.remember(run("/wt"))
        repository.remember(run(nil))
        #expect(repository.recent.map(\.checkout) == [nil, "/wt"])
    }

    @Test func aWorktreeReadsTheEditorFilesOfTheFolderAddedWhenItHasNone() {
        let added = TemporaryFolder([".vscode/launch.json": "{\"configurations\": []}", ".vscode/settings.json": "{}"])
        let worktree = TemporaryFolder([".vscode/settings.json": "{\"dart.flutterRunAdditionalArgs\": [\"--x\"]}"])
        let editor = EditorConfig(root: worktree.path, fallback: added.path)
        #expect(editor.launch != nil)
        // Its own file wins over the one of the folder added.
        #expect(editor.flutterRunArguments == ["--x"])
        #expect(editor.presentFiles == ["launch.json", "settings.json"])
        #expect(EditorConfig(root: worktree.path).launch == nil)
    }

    @Test func configurationsAreBuiltFromTheWorktreeFolder() {
        let added = TemporaryFolder(["pubspec.yaml": "dependencies:\n  flutter:\n    sdk: flutter\n", "lib/main.dart": ""])
        let worktree = TemporaryFolder(["pubspec.yaml": "dependencies:\n  flutter:\n    sdk: flutter\n", "lib/main.dart": "", "lib/main_dev.dart": ""])
        let project = Project(path: added.path, stacks: [.flutter]).using(Worktree(path: worktree.path, branch: "x"))
        let configurations = RunConfigurationBuilder.configurations(for: project, environment: [:])
        #expect(configurations.map(\.name) == ["main", "main_dev"])
        guard case let .flutter(launch) = configurations[0].kind else {
            Issue.record("expected Flutter")
            return
        }
        #expect(launch.workingDirectory == worktree.path)
    }
}

// MARK: Command line

struct WorktreeMatcherTests {
    private let app = Project(path: "/work/app", stacks: [.flutter])
    private let other = Project(path: "/work/other", stacks: [.ios])
    private var worktrees: ProjectMatcher.Worktrees {
        [app.id: [
            Worktree(path: "/work/app", branch: "main"),
            Worktree(path: "/work/app/.claude/worktrees/wt1", branch: "luis/feat"),
            Worktree(path: "/home/me/.cursor/worktrees/app/6xys", branch: "release/4.4.0"),
        ]]
    }

    private func resolve(
        query: String? = nil, folder: String? = nil, worktree: String? = nil
    ) -> Result<Project, AgentError> {
        ProjectMatcher.resolve([app, other], query: query, workingFolder: folder, worktree: worktree, worktrees: worktrees)
    }

    private func branch(_ result: Result<Project, AgentError>) -> String? {
        try? result.get().branchName
    }

    @Test func aFolderInAWorktreeOutsideTheProjectIsTheProject() throws {
        let found = try resolve(folder: "/home/me/.cursor/worktrees/app/6xys/lib").get()
        #expect(found.id == app.id && found.branchName == "release/4.4.0")
        #expect(found.root == "/home/me/.cursor/worktrees/app/6xys")
    }

    @Test func aWorktreeInsideTheProjectWinsOverTheProjectItself() throws {
        let found = try resolve(folder: "/work/app/.claude/worktrees/wt1/ios").get()
        #expect(found.branchName == "luis/feat" && found.isLinkedCheckout)
        let main = try resolve(folder: "/work/app/lib").get()
        #expect(main.branchName == "main" && !main.isLinkedCheckout)
    }

    @Test func theWorktreeIsAskedForByBranchFolderNameOrFolder() {
        #expect(branch(resolve(query: "app", worktree: "release/4.4.0")) == "release/4.4.0")
        #expect(branch(resolve(query: "app", worktree: "LUIS/FEAT")) == "luis/feat")
        #expect(branch(resolve(query: "app", worktree: "6xys")) == "release/4.4.0")
        #expect(branch(resolve(query: "app", worktree: "/work/app/.claude/worktrees/wt1/")) == "luis/feat")
        // It wins over the folder the command runs in.
        #expect(branch(resolve(folder: "/work/app/lib", worktree: "luis/feat")) == "luis/feat")
    }

    @Test func aWorktreeThatIsNotThereIsAUsageErrorListingTheOthers() {
        guard case let .failure(error) = resolve(query: "app", worktree: "nada") else {
            Issue.record("expected a failure")
            return
        }
        #expect(error.code == .usage && error.message.contains("release/4.4.0") && error.message.contains("main"))
        guard case let .failure(plain) = resolve(query: "other", worktree: "x") else {
            Issue.record("expected a failure")
            return
        }
        #expect(plain.message.contains("only its own folder"))
    }

    @Test func withoutWorktreesNothingChanges() throws {
        let found = try ProjectMatcher.resolve([app, other], query: nil, workingFolder: "/work/app/lib").get()
        #expect(found.id == app.id && found.checkout == nil && found.root == "/work/app")
    }
}

// MARK: Support

private func git(_ arguments: [String], in folder: String) {
    let process = Process()
    process.executableURL = URL(filePath: "/usr/bin/git")
    process.arguments = ["-C", folder, "-c", "user.name=t", "-c", "user.email=t@t", "-c", "commit.gpgsign=false"] + arguments
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    try? process.run()
    process.waitUntilExit()
}
