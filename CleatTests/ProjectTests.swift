import Foundation
import Testing
@testable import Cleat

struct JSONCTests {
    @Test func readsCommentsAndTrailingCommas() throws {
        let text = """
        {
          // line comment
          "url": "http://example.com/*not a comment*/", /* block
          comment */
          "list": [1, 2, ],
          "quote": "a \\" // b",
          "nested": {"x": 1,},
        }
        """
        let object = try #require(JSONC.object(from: text) as? [String: Any])
        #expect(object["url"] as? String == "http://example.com/*not a comment*/")
        #expect(object["list"] as? [Int] == [1, 2])
        #expect(object["quote"] as? String == "a \" // b")
    }

    @Test(arguments: ["", "{", "// only a comment"])
    func invalidTextIsNil(text: String) {
        #expect(JSONC.object(from: text) == nil)
    }
}

struct StackDetectorTests {
    private let pubspec = "name: app\ndependencies:\n  flutter:\n    sdk: flutter\n"
    private let application = "plugins { id(\"com.android.application\") }"

    @Test func aFlutterProjectIsOneStack() {
        let folder = TemporaryFolder([
            "pubspec.yaml": pubspec,
            "android/settings.gradle": "include ':app'",
            "android/app/build.gradle": application,
            "ios/Runner.xcodeproj/project.pbxproj": "",
        ])
        #expect(StackDetector.detect(at: folder.path) == .init(stacks: [.flutter], androidModules: ["app"]))
    }

    @Test func aDartPackageWithoutFlutterIsNotFlutter() {
        let folder = TemporaryFolder(["pubspec.yaml": "name: tool\ndependencies:\n  args: any\n"])
        #expect(StackDetector.detect(at: folder.path).stacks.isEmpty)
    }

    @Test func findsAndroidAndIOS() {
        let folder = TemporaryFolder([
            "settings.gradle.kts": "// include(\":old\")\ninclude(\n  \":app\",\n  \":lib\"\n)\ninclude(\":tv:box\")",
            "app/build.gradle.kts": "plugins { alias(libs.plugins.android.application) }",
            "lib/build.gradle.kts": "plugins { id(\"com.android.library\") }",
            "tv/box/build.gradle": application,
            "App.xcodeproj/project.pbxproj": "",
        ])
        #expect(StackDetector.detect(at: folder.path) == .init(stacks: [.android, .ios], androidModules: ["app", "tv:box"]))
    }

    @Test func prefersTheWorkspace() {
        let folder = TemporaryFolder(["App.xcodeproj/a": "", "App.xcworkspace/a": ""])
        #expect(StackDetector.iosContainer(at: folder.path) == "App.xcworkspace")
    }
}

@MainActor
struct ProjectRepositoryTests {
    @Test func addsOnceKeepsAndRemovesWithoutTouchingDisk() throws {
        let data = TemporaryFolder()
        let folder = TemporaryFolder(["README.md": "x"])
        let repository = ProjectRepository(directory: data.url)
        let project = try repository.add(path: folder.path + "/").get()
        _ = repository.add(path: folder.path)
        #expect(repository.projects.count == 1)
        #expect(project.stacks.isEmpty)
        #expect(ProjectRepository(directory: data.url).projects == repository.projects)
        repository.remove(project.id)
        #expect(FileManager.default.fileExists(atPath: folder.path + "/README.md"))
    }

    @Test func keepsTheOrderTheUserDragged() throws {
        let data = TemporaryFolder()
        let folders = [TemporaryFolder(), TemporaryFolder(), TemporaryFolder()]
        let repository = ProjectRepository(directory: data.url)
        let ids = try folders.map { try repository.add(path: $0.path).get().id }
        repository.move(at: [2], to: 0)
        #expect(repository.projects.map(\.id) == [ids[2], ids[0], ids[1]])
        repository.move(at: [0], to: 3)
        #expect(ProjectRepository(directory: data.url).projects.map(\.id) == ids)
    }

    @Test func rejectsFiles() {
        let folder = TemporaryFolder(["a.txt": ""])
        #expect(throws: StoreError.self) {
            try ProjectRepository(directory: TemporaryFolder().url).add(path: folder.path + "/a.txt").get()
        }
    }
}

struct EditorConfigTests {
    @Test func readsTheFlutterSettings() {
        let folder = TemporaryFolder([".vscode/settings.json": """
            {"dart.flutterSdkPath": ".fvm/sdk", "dart.flutterRunAdditionalArgs": ["--no-pub"],}
            """])
        let config = EditorConfig(root: folder.path)
        #expect(config.flutterTool == .projectFlutter(sdk: "\(folder.path)/.fvm/sdk"))
        #expect(config.flutterRunArguments == ["--no-pub"])
        #expect(config.presentFiles == ["settings.json"])
    }

    @Test @MainActor func readsTheSDKBetweenNotices() throws {
        let sdk = try FlutterSDKService.parse("Welcome!\n{\"flutterRoot\": \"/f\", \"flutterVersion\": \"3.1\"}\n")
        #expect(sdk == FlutterSDK(root: "/f", version: "3.1"))
        #expect(throws: ToolError.self) { try FlutterSDKService.parse("nope") }
    }
}
