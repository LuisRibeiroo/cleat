import CryptoKit
import Foundation

/// Downloads a release, checks it, and hands the swap to a script that waits for Cleat to quit
/// (an app cannot replace itself while it runs). Quitting is the caller's, after this succeeds.
struct UpdateInstaller: Sendable {
    var runner: any ProcessRunning
    var bundleIdentifier: String
    /// What the script opens the app with once it is swapped.
    var opener = "/usr/bin/open"
    var download: @Sendable (URL) async throws -> Data = { url in
        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    /// The swap runs after the app quit. The new copy goes next to the old one first, so a
    /// failure leaves the old one in place; the app opens again either way.
    /// Arguments: the pid to wait for, the app, the unpacked new app, the work folder, the opener.
    private static let swapScript = """
    n=0
    while kill -0 "$1" 2>/dev/null; do
      n=$((n+1)); if [ "$n" -gt 600 ]; then rm -rf "$4"; exit 1; fi
      sleep 0.2
    done
    # A bundle URL's path ends in a slash, which would put the .new and .old copies inside the app.
    app="${2%/}"
    rm -rf "$app.new" "$app.old"
    if ditto "$3" "$app.new" && mv "$app" "$app.old" && mv "$app.new" "$app"; then
      rm -rf "$app.old"
      xattr -dr com.apple.quarantine "$app" 2>/dev/null
    else
      rm -rf "$app.new"
      if [ -d "$app.old" ] && [ ! -d "$app" ]; then mv "$app.old" "$app"; fi
    fi
    rm -rf "$4"
    "$5" "$app"
    """

    func install(
        _ update: AvailableUpdate, replacing app: URL, waitingFor pid: pid_t = ProcessInfo.processInfo.processIdentifier
    ) async -> Result<Void, UpdateError> {
        let folder = app.deletingLastPathComponent().path(percentEncoded: false)
        guard FileManager.default.isWritableFile(atPath: folder) else { return .failure(.notWritable(folder)) }
        let work = FileManager.default.temporaryDirectory.appending(path: "cleat-update-\(UUID().uuidString)")
        let new: URL
        switch await prepare(update, in: work) {
        case let .success(url):
            new = url
        case let .failure(error):
            try? FileManager.default.removeItem(at: work)
            return .failure(error)
        }
        let request = ProcessRequest(
            executable: "/bin/sh",
            arguments: ["-c", Self.swapScript, "sh", String(pid), app.path(percentEncoded: false),
                        new.path(percentEncoded: false), work.path(percentEncoded: false), opener])
        do {
            _ = try runner.spawnDetached(
                request, logFile: FileManager.default.temporaryDirectory.appending(path: "cleat-update.log").path)
            return .success(())
        } catch {
            try? FileManager.default.removeItem(at: work)
            return .failure(.unpackFailed("could not start the installer"))
        }
    }

    /// The new `Cleat.app`, downloaded, checked against its checksum, unpacked and verified.
    private func prepare(_ update: AvailableUpdate, in work: URL) async -> Result<URL, UpdateError> {
        let archive: Data
        let listing: Data
        do {
            archive = try await download(update.archive)
            listing = try await download(update.checksum)
        } catch {
            return .failure(.offline(error.localizedDescription))
        }
        guard Self.checksumMatches(archive, listing: String(decoding: listing, as: UTF8.self)) else {
            return .failure(.checksumMismatch)
        }
        let zip = work.appending(path: ReleaseService.archiveName)
        let unpacked = work.appending(path: "unpacked")
        do {
            try FileManager.default.createDirectory(at: unpacked, withIntermediateDirectories: true)
            try archive.write(to: zip)
            let output = try await runner.run(
                ProcessRequest(executable: "/usr/bin/ditto", arguments: ["-x", "-k", zip.path, unpacked.path]),
                timeout: .seconds(120))
            guard output.isSuccess else { return .failure(.unpackFailed(output.diagnostic)) }
        } catch {
            return .failure(.unpackFailed(error.localizedDescription))
        }
        let new = unpacked.appending(path: "Cleat.app")
        return await verify(new, is: update.version).map { new }
    }

    /// The right app, at the right version, with an intact signature.
    private func verify(_ app: URL, is version: AppVersion) async -> Result<Void, UpdateError> {
        let info = NSDictionary(contentsOf: app.appending(path: "Contents/Info.plist")) as? [String: Any]
        guard info?["CFBundleIdentifier"] as? String == bundleIdentifier else {
            return .failure(.invalidApp("it is not Cleat"))
        }
        guard let found = (info?["CFBundleShortVersionString"] as? String).flatMap(AppVersion.init), found == version else {
            return .failure(.invalidApp("it is not version \(version)"))
        }
        let output = try? await runner.run(
            ProcessRequest(
                executable: "/usr/bin/codesign",
                arguments: ["--verify", "--deep", "--strict", app.path(percentEncoded: false)]),
            timeout: .seconds(60))
        return output?.isSuccess == true ? .success(()) : .failure(.invalidApp("its signature is not valid"))
    }

    /// `shasum` output (`<hex>  Cleat.zip`) against the archive.
    static func checksumMatches(_ archive: Data, listing: String) -> Bool {
        guard let expected = listing.split(whereSeparator: \.isWhitespace).first?.lowercased(),
              expected.count == 64 else { return false }
        return SHA256.hash(data: archive).map { String(format: "%02x", $0) }.joined() == expected
    }
}
