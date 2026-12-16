import Foundation

/// Asks GitHub for the latest release of Cleat and says whether it is newer than this app.
struct ReleaseService: Sendable {
    static let archiveName = "Cleat.zip"
    static let checksumName = "Cleat.zip.sha256"

    var repository = "LuisRibeiroo/cleat"
    var current: AppVersion
    /// The network, replaceable in tests.
    var fetch: @Sendable (URL) async throws -> Data = { url in
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    /// Nil when this app is the latest, or newer.
    func newerRelease() async -> Result<AvailableUpdate?, UpdateError> {
        guard let url = URL(string: "https://api.github.com/repos/\(repository)/releases/latest") else {
            return .failure(.unreadableRelease)
        }
        let data: Data
        do {
            data = try await fetch(url)
        } catch {
            return .failure(.offline(error.localizedDescription))
        }
        return Self.parse(data).map { update in update.version > current ? update : nil }
    }

    /// The `releases/latest` answer. Only https downloads from github.com count, so a changed
    /// answer cannot point the installer anywhere else.
    static func parse(_ data: Data) -> Result<AvailableUpdate, UpdateError> {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        guard let release = try? decoder.decode(Release.self, from: data),
              !release.draft, !release.prerelease,
              let version = AppVersion(release.tagName),
              let page = githubURL(release.htmlUrl)
        else { return .failure(.unreadableRelease) }
        func asset(_ name: String) -> URL? {
            release.assets.first { $0.name == name }.flatMap { githubURL($0.browserDownloadUrl) }
        }
        guard let archive = asset(archiveName), let checksum = asset(checksumName) else {
            return .failure(.missingAssets)
        }
        return .success(AvailableUpdate(version: version, page: page, archive: archive, checksum: checksum))
    }

    private static func githubURL(_ text: String) -> URL? {
        guard let url = URL(string: text), url.scheme == "https", url.host() == "github.com" else { return nil }
        return url
    }

    private struct Release: Decodable {
        struct Asset: Decodable {
            let name: String
            let browserDownloadUrl: String
        }

        let tagName: String
        let htmlUrl: String
        let draft: Bool
        let prerelease: Bool
        let assets: [Asset]
    }
}
