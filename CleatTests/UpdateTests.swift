import CryptoKit
import Foundation
import Testing
@testable import Cleat

struct AppVersionTests {
    @Test func readsTagsAndOrdersThem() throws {
        #expect(try #require(AppVersion("0.2.0")) > #require(AppVersion("0.1.9")))
        #expect(try #require(AppVersion("v1.0.0")) > #require(AppVersion("0.99.99")))
        #expect(try #require(AppVersion("0.10.0")) > #require(AppVersion("0.9.0")))
        #expect(AppVersion(" v1.2.3 ")?.description == "1.2.3")
        #expect(AppVersion("1.2.3") == AppVersion("v1.2.3"))
    }

    @Test(arguments: ["", "v", "1", "1.2", "1.2.3.4", "1.2.x", "1..3", "-1.2.3", "+1.2.3", "1.2.3-beta", "latest", "١.٢.٣"])
    func refusesWhatIsNotAVersion(text: String) {
        #expect(AppVersion(text) == nil)
    }
}

struct ReleaseParsingTests {
    private func release(
        tag: String = "v0.2.0", draft: Bool = false, prerelease: Bool = false,
        page: String = "https://github.com/LuisRibeiroo/cleat/releases/tag/v0.2.0",
        zip: String = "https://github.com/LuisRibeiroo/cleat/releases/download/v0.2.0/Cleat.zip",
        sha: String = "https://github.com/LuisRibeiroo/cleat/releases/download/v0.2.0/Cleat.zip.sha256",
        names: [String] = ["Cleat.zip", "Cleat.zip.sha256"]
    ) -> Data {
        let assets = zip_(names, [zip, sha])
        return Data("""
        {"tag_name":"\(tag)","html_url":"\(page)","draft":\(draft),"prerelease":\(prerelease),"assets":[\(assets)]}
        """.utf8)
    }

    private func zip_(_ names: [String], _ urls: [String]) -> String {
        zip(names, urls).map { #"{"name":"\#($0)","browser_download_url":"\#($1)"}"# }.joined(separator: ",")
    }

    @Test func aReleaseGivesItsVersionPageAndAssets() throws {
        let update = try ReleaseService.parse(release()).get()
        #expect(update.version.description == "0.2.0")
        #expect(update.archive.lastPathComponent == "Cleat.zip")
        #expect(update.checksum.lastPathComponent == "Cleat.zip.sha256")
        #expect(update.page.host() == "github.com")
    }

    @Test func aDraftAPrereleaseOrANonVersionTagIsNotAnUpdate() {
        for data in [release(draft: true), release(prerelease: true), release(tag: "nightly")] {
            #expect(ReleaseService.parse(data) == .failure(.unreadableRelease))
        }
    }

    @Test func aMissingAssetIsReported() {
        #expect(ReleaseService.parse(release(names: ["Cleat.zip", "notes.txt"])) == .failure(.missingAssets))
        #expect(ReleaseService.parse(release(names: [])) == .failure(.missingAssets))
    }

    @Test func onlyHTTPSDownloadsFromGitHubAreAccepted() {
        let elsewhere = release(zip: "https://example.com/Cleat.zip")
        let plain = release(sha: "http://github.com/LuisRibeiroo/cleat/Cleat.zip.sha256")
        #expect(ReleaseService.parse(elsewhere) == .failure(.missingAssets))
        #expect(ReleaseService.parse(plain) == .failure(.missingAssets))
        #expect(ReleaseService.parse(release(page: "https://example.com/x")) == .failure(.unreadableRelease))
    }

    @Test func unreadableAnswersFail() {
        for text in ["", "not json", "{}", "[]", #"{"message":"Not Found"}"#] {
            #expect(ReleaseService.parse(Data(text.utf8)) == .failure(.unreadableRelease))
        }
    }

    @Test func onlyANewerReleaseIsAnUpdate() async throws {
        func result(current: String) async -> Result<AvailableUpdate?, UpdateError> {
            let data = release()
            return await ReleaseService(current: AppVersion(current)!, fetch: { _ in data }).newerRelease()
        }
        #expect(try await result(current: "0.1.0").get()?.version.description == "0.2.0")
        #expect(try await result(current: "0.2.0").get() == nil)
        #expect(try await result(current: "0.3.0").get() == nil)
    }
}

struct ChecksumTests {
    private let archive = Data("an archive".utf8)

    private var digest: String { SHA256.hash(data: archive).map { String(format: "%02x", $0) }.joined() }

    @Test func aShasumLineMatchesItsFile() {
        #expect(UpdateInstaller.checksumMatches(archive, listing: "\(digest)  Cleat.zip\n"))
        #expect(UpdateInstaller.checksumMatches(archive, listing: digest.uppercased()))
    }

    @Test func anythingElseDoesNot() {
        #expect(!UpdateInstaller.checksumMatches(Data("changed".utf8), listing: "\(digest)  Cleat.zip"))
        #expect(!UpdateInstaller.checksumMatches(archive, listing: ""))
        #expect(!UpdateInstaller.checksumMatches(archive, listing: "abc123  Cleat.zip"))
        #expect(!UpdateInstaller.checksumMatches(archive, listing: "<html>Not Found</html>"))
    }
}

private extension Result {
    var error: Failure? {
        if case let .failure(error) = self { return error }
        return nil
    }
}

@MainActor
struct UpdateFlowTests {
    private func repository(
        current: String = "0.1.0", source: InstallSource = .direct, answer: Result<Data, URLError>
    ) -> UpdateRepository {
        let releases = ReleaseService(
            current: AppVersion(current)!,
            fetch: { _ in try answer.get() })
        let installer = UpdateInstaller(runner: ProcessRunner(), bundleIdentifier: "io.luisribeiroo.cleat")
        return UpdateRepository(releases: releases, installer: installer, source: source)
    }

    private let newer = Data("""
    {"tag_name":"v0.2.0","html_url":"https://github.com/LuisRibeiroo/cleat/releases/tag/v0.2.0","draft":false,
     "prerelease":false,"assets":[
      {"name":"Cleat.zip","browser_download_url":"https://github.com/LuisRibeiroo/cleat/releases/download/v0.2.0/Cleat.zip"},
      {"name":"Cleat.zip.sha256","browser_download_url":"https://github.com/LuisRibeiroo/cleat/releases/download/v0.2.0/Cleat.zip.sha256"}]}
    """.utf8)

    @Test func aCheckFindsTheUpdateAndAFailedOneKeepsIt() async throws {
        let found = repository(answer: .success(newer))
        #expect(found.available == nil && found.lastChecked == nil)
        _ = await found.check()
        #expect(found.available?.version.description == "0.2.0")
        #expect(found.lastChecked != nil)

        let offline = repository(answer: .failure(URLError(.notConnectedToInternet)))
        let result = await offline.check()
        guard case .failure(.offline) = result else {
            Issue.record("expected an offline failure")
            return
        }
        #expect(offline.available == nil && offline.lastChecked == nil)
    }

    @Test func aHomebrewInstallIsNeverReplacedByTheApp() async {
        let brew = repository(source: .homebrew, answer: .success(newer))
        _ = await brew.check()
        #expect(await brew.install().error == .ownedByHomebrew)
    }

    @Test func autoUpdateIsOnByDefaultAndTheChoiceIsKept() throws {
        var settings = AppSettings()
        #expect(settings.autoUpdate)
        settings.autoUpdate = false
        let decoded = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings))
        #expect(!decoded.autoUpdate)
    }

    @Test func homebrewIsDetectedFromItsCaskroom() {
        let owned = FileSystem(isDirectory: { $0 == "/opt/homebrew/Caskroom/cleat" }, isExecutable: { _ in false })
        #expect(InstallSourceDetector(fileSystem: owned).detect() == .homebrew)
        let none = FileSystem(isDirectory: { _ in false }, isExecutable: { _ in false })
        #expect(InstallSourceDetector(fileSystem: none).detect() == .direct)
    }
}

struct UpdateInstallerTests {
    private let update = AvailableUpdate(
        version: AppVersion("9.9.9")!,
        page: URL(string: "https://github.com/LuisRibeiroo/cleat/releases/tag/v9.9.9")!,
        archive: URL(string: "https://github.com/LuisRibeiroo/cleat/releases/download/v9.9.9/Cleat.zip")!,
        checksum: URL(string: "https://github.com/LuisRibeiroo/cleat/releases/download/v9.9.9/Cleat.zip.sha256")!)

    /// A `Cleat.app` that holds an Info.plist, and an executable signed ad hoc when asked, zipped.
    private func zippedApp(identifier: String, version: String, signed: Bool = false) async throws -> Data {
        let folder = TemporaryFolder()
        let contents = folder.url.appending(path: "Cleat.app/Contents")
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        let info = [
            "CFBundleIdentifier": identifier, "CFBundleShortVersionString": version, "CFBundleExecutable": "Cleat",
        ]
        try (info as NSDictionary).write(to: contents.appending(path: "Info.plist"))
        if signed {
            let binaries = contents.appending(path: "MacOS")
            try FileManager.default.createDirectory(at: binaries, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: URL(filePath: "/usr/bin/true"), to: binaries.appending(path: "Cleat"))
            let sign = ProcessRequest(
                executable: "/usr/bin/codesign",
                arguments: ["--force", "--sign", "-", folder.url.appending(path: "Cleat.app").path])
            _ = try await ProcessRunner().run(sign, timeout: .seconds(30))
        }
        let zip = folder.url.appending(path: "Cleat.zip")
        let request = ProcessRequest(
            executable: "/usr/bin/ditto",
            arguments: ["-c", "-k", "--keepParent", folder.url.appending(path: "Cleat.app").path, zip.path])
        _ = try await ProcessRunner().run(request, timeout: .seconds(30))
        return try Data(contentsOf: zip)
    }

    private func installer(serving archive: Data, listing: String) -> UpdateInstaller {
        UpdateInstaller(
            runner: ProcessRunner(), bundleIdentifier: "io.luisribeiroo.cleat", opener: "/usr/bin/true",
            download: { url in url.lastPathComponent == "Cleat.zip" ? archive : Data(listing.utf8) })
    }

    private func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private func failure(_ archive: Data, listing: String? = nil) async -> UpdateError? {
        let target = TemporaryFolder().url.appending(path: "Cleat.app")
        try? FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        let result = await installer(serving: archive, listing: listing ?? "\(digest(archive))  Cleat.zip")
            .install(update, replacing: target)
        if case let .failure(error) = result { return error }
        return nil
    }

    /// The app passes its bundle URL, whose path ends in a slash.
    @Test func theNewAppTakesThePlaceOfTheOld() async throws {
        let archive = try await zippedApp(identifier: "io.luisribeiroo.cleat", version: "9.9.9", signed: true)
        let folder = TemporaryFolder()
        let target = folder.url.appending(path: "Cleat.app", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(
            at: target.appending(path: "Contents"), withIntermediateDirectories: true)
        try await installer(serving: archive, listing: "\(digest(archive))  Cleat.zip")
            .install(update, replacing: target, waitingFor: pid_t.max).get()

        let info = target.appending(path: "Contents/Info.plist")
        for _ in 0..<50 where !FileManager.default.fileExists(atPath: info.path) {
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(NSDictionary(contentsOf: info)?["CFBundleShortVersionString"] as? String == "9.9.9")
    }

    @Test func nothingIsInstalledWhenTheDownloadIsNotWhatWasPublished() async throws {
        let app = try await zippedApp(identifier: "io.luisribeiroo.cleat", version: "9.9.9")
        #expect(await failure(app, listing: "\(digest(Data("other".utf8)))  Cleat.zip") == .checksumMismatch)
    }
}
