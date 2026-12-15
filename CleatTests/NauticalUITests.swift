import AppKit
import Foundation
import Testing
@testable import Cleat

@MainActor
struct DeviceListTests {
    private func device(
        _ name: String, _ platform: Device.Platform, _ kind: Device.Kind, _ state: Device.State
    ) -> Device {
        Device(id: name, name: name, platform: platform, kind: kind, state: state)
    }

    private var devices: [Device] {
        [
            device("Pixel 8", .android, .emulator, .shutdown),
            device("iPhone 16", .ios, .simulator, .booted),
            device("Work iPhone", .ios, .physical, .connected),
            device("iPad", .ios, .simulator, .booting),
            device("Galaxy", .android, .physical, .connected),
        ]
    }

    @Test func oneListOrdersReadyFirstThenChangingThenTheRest() {
        let rows = DevicesViewModel.rows(devices, filter: .all, search: "")
        #expect(rows.map(\.name) == ["Galaxy", "iPhone 16", "Work iPhone", "iPad", "Pixel 8"])
    }

    @Test func filtersByPlatformAndSearchesByName() {
        #expect(DevicesViewModel.rows(devices, filter: .ios, search: "").count == 3)
        #expect(DevicesViewModel.rows(devices, filter: .android, search: "").map(\.name) == ["Galaxy", "Pixel 8"])
        #expect(DevicesViewModel.rows(devices, filter: .all, search: " pix ").map(\.name) == ["Pixel 8"])
        #expect(DevicesViewModel.rows([], filter: .all, search: "").isEmpty)
    }
}

struct ProjectIconServiceTests {
    private let service = ProjectIconService()

    private func project(at folder: TemporaryFolder, _ stacks: [Stack], modules: [String] = []) -> Project {
        Project(path: folder.path, stacks: stacks, androidModules: modules)
    }

    @Test func aFlutterProjectUsesTheLargestIOSIcon() throws {
        let set = "ios/Runner/Assets.xcassets/AppIcon.appiconset"
        let folder = TemporaryFolder([
            "\(set)/Contents.json": """
            {"images":[
              {"filename":"small.png","size":"20x20","scale":"2x"},
              {"filename":"big.png","size":"1024x1024","scale":"1x"},
              {"filename":"missing.png","size":"2048x2048","scale":"1x"}]}
            """,
            "\(set)/small.png": "x", "\(set)/big.png": "x",
        ])
        let url = try #require(service.iconURL(for: project(at: folder, [.flutter])))
        #expect(url.lastPathComponent == "big.png")
    }

    @Test func anAndroidProjectUsesTheDensestLauncherIcon() throws {
        let res = "app/src/main/res"
        let folder = TemporaryFolder(["\(res)/mipmap-hdpi/ic_launcher.png": "x", "\(res)/mipmap-xxhdpi/ic_launcher.png": "x"])
        let url = try #require(service.iconURL(for: project(at: folder, [.android], modules: ["app"])))
        #expect(url.path.contains("mipmap-xxhdpi"))
    }

    @Test func aNativeIOSProjectFindsTheIconBelowItsRootAndSkipsPods() throws {
        let folder = TemporaryFolder([
            "Pods/Dep/AppIcon.appiconset/Contents.json": #"{"images":[{"filename":"pod.png","size":"1024x1024","scale":"1x"}]}"#,
            "Pods/Dep/AppIcon.appiconset/pod.png": "x",
            "App/Assets.xcassets/AppIcon.appiconset/Contents.json": #"{"images":[{"filename":"app.png","size":"1024x1024","scale":"1x"}]}"#,
            "App/Assets.xcassets/AppIcon.appiconset/app.png": "x",
        ])
        let url = try #require(service.iconURL(for: project(at: folder, [.ios])))
        #expect(url.lastPathComponent == "app.png")
    }

    @Test func aProjectWithoutAnIconHasNone() {
        #expect(service.iconURL(for: project(at: TemporaryFolder(), [.flutter, .android, .ios])) == nil)
        #expect(service.iconURL(for: Project(path: "/does/not/exist")) == nil)
    }
}

@MainActor
struct LogSourceListTests {
    private func model(_ folder: TemporaryFolder) -> (LogsViewModel, LogRepository) {
        let repository = LogRepository(settings: SettingsRepository(directory: folder.url))
        return (LogsViewModel(repository: repository), repository)
    }

    @Test func streamsAreGroupedByDeviceInOrderOfAppearance() {
        let (model, repository) = model(TemporaryFolder())
        _ = repository.open(title: "a", detail: "Pixel", format: .plain)
        _ = repository.open(title: "b", detail: "iPhone", format: .plain)
        _ = repository.open(title: "c", detail: "Pixel", format: .plain)
        #expect(model.streamGroups.map(\.title) == ["Pixel", "iPhone"])
        #expect(model.streamGroups.first?.streams.map(\.title) == ["a", "c"])
    }

    @Test func selectingASourceSwitchesBetweenAStreamAndAFile() {
        let (model, repository) = model(TemporaryFolder())
        let stream = repository.open(title: "a", detail: "Pixel", format: .plain)
        model.source = .file(URL(filePath: "/nowhere.log"))
        #expect(model.tab == .files)
        model.source = .stream(stream.id)
        #expect(model.tab == .streams)
        #expect(model.source == .stream(stream.id))
    }
}

/// These change `NSApp.appearance`, which is global, so they run one at a time.
@MainActor
@Suite(.serialized)
struct AppearancePreferenceTests {
    @Test func settingsSavedBeforeTheOptionFollowTheSystem() throws {
        let old = Data(#"{"logBufferMegabytes":50}"#.utf8)
        #expect(try JSONDecoder().decode(AppSettings.self, from: old).appearance == .system)
    }

    @Test func theChoiceIsSavedAndAppliedToTheApp() {
        let folder = TemporaryFolder()
        let settings = SettingsRepository(directory: folder.url)
        let model = PreferencesViewModel(settings: settings, logs: LogRepository(settings: settings))
        defer { NSApp.appearance = nil }
        #expect(model.appearance == .system)
        model.appearance = .dark
        #expect(NSApp.appearance?.name == .darkAqua)
        #expect(SettingsRepository(directory: folder.url).settings.appearance == .dark)
        model.appearance = .system
        #expect(NSApp.appearance == nil)
    }

    /// Red channel of the icon's background, near a corner of the squircle.
    private func background() throws -> CGFloat {
        let data = try #require(NSApp.applicationIconImage.tiffRepresentation)
        let rep = try #require(NSBitmapImageRep(data: data))
        let point = rep.pixelsWide * 3 / 10
        return try #require(rep.colorAt(x: point, y: point)).redComponent
    }

    @Test func theDockIconIsSandInTheLightThemeAndPetrolInTheDarkOne() throws {
        let service = DockIconService()
        defer { NSApp.appearance = nil }
        NSApp.appearance = NSAppearance(named: .aqua)
        service.start()
        #expect(try background() > 0.8)
        NSApp.appearance = NSAppearance(named: .darkAqua)
        #expect(try background() < 0.3)
    }
}

@MainActor
struct CustomProjectIconTests {
    private func writePNG(to url: URL, side: Int) throws {
        let rep = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        try #require(rep.representation(using: .png, properties: [:])).write(to: url)
    }

    private func model(_ data: TemporaryFolder, project: TemporaryFolder) -> (ProjectsViewModel, Project.ID) {
        let repository = ProjectRepository(directory: data.url)
        repository.add(path: project.path)
        let id = repository.projects[0].id
        let model = ProjectsViewModel(
            repository: repository, flutter: FlutterSDKService(tools: ScriptedTools([:])),
            detection: OptionDetectionService(tools: ScriptedTools([:])), environment: { [:] })
        return (model, id)
    }

    @Test func aChosenImageIsKeptAndWinsOverTheDetectedOne() async throws {
        let data = TemporaryFolder(), project = TemporaryFolder(["android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png": "x"])
        let source = data.url.appending(path: "chosen.png")
        try writePNG(to: source, side: 2_048)
        let (model, id) = model(data, project: project)
        model.setIcon(from: source, for: id)
        let kept = data.url.appending(path: "ProjectIcons/\(id.uuidString).png")
        #expect(FileManager.default.fileExists(atPath: kept.path))
        #expect(NSImage(contentsOf: kept)?.representations.first?.pixelsWide == CustomProjectIconService.maxPixels)
        #expect(model.icons[id] != nil)
        #expect(model.iconError == nil)
        // A new session reads it from Cleat's copy, even after the original is gone.
        try FileManager.default.removeItem(at: source)
        let (again, _) = self.model(data, project: project)
        await again.loadIcon(for: again.projects[0])
        #expect(again.icons[id] != nil)
    }

    @Test func somethingThatIsNotAnImageIsRefusedWithAMessage() {
        let data = TemporaryFolder(["notes.txt": "hello"]), project = TemporaryFolder()
        let (model, id) = model(data, project: project)
        model.setIcon(from: data.url.appending(path: "notes.txt"), for: id)
        #expect(model.iconError?.contains("notes.txt") == true)
        #expect(model.icons[id] == nil)
        #expect(model.projects[0].customIcon == nil)
    }

    @Test func goingBackToTheDetectedIconDeletesTheCopy() async throws {
        let data = TemporaryFolder(), project = TemporaryFolder()
        let source = data.url.appending(path: "chosen.png")
        try writePNG(to: source, side: 64)
        let (model, id) = model(data, project: project)
        model.setIcon(from: source, for: id)
        await model.useDetectedIcon(for: id)
        #expect(model.projects[0].customIcon == nil)
        #expect(model.icons[id] == nil)
        #expect(!FileManager.default.fileExists(atPath: data.url.appending(path: "ProjectIcons/\(id.uuidString).png").path))
    }
}
