import Foundation

/// What a build file is, and the identifier of the app inside it.
@MainActor
struct ArtifactReader {
    let tools: any ToolInvoking
    let runner: any ProcessRunning
    let settings: SettingsRepository

    static func artifact(at path: String) -> BuildArtifact? {
        let path = path.trimmingSuffix("/")
        switch (path as NSString).pathExtension.lowercased() {
        case "apk": return BuildArtifact(path: path, kind: .apk)
        case "aab": return BuildArtifact(path: path, kind: .aab)
        case "ipa": return BuildArtifact(path: path, kind: .ipa)
        case "app":
            // Built for a Simulator and for a phone, an `.app` looks the same from outside.
            let platforms = info(atApp: path)?["CFBundleSupportedPlatforms"] as? [String] ?? []
            return BuildArtifact(path: path, kind: platforms.contains("iPhoneOS") ? .deviceApp : .simulatorApp)
        default: return nil
        }
    }

    /// `nil` when it cannot be read; the user then picks the app from the Device's list.
    func appID(of artifact: BuildArtifact) async -> String? {
        switch artifact.kind {
        case .simulatorApp, .deviceApp:
            return Self.info(atApp: artifact.path)?["CFBundleIdentifier"] as? String
        case .apk: return await packageName(ofAPK: artifact.path)
        case .aab:
            let arguments = ["dump", "manifest", "--bundle=\(artifact.path)", "--xpath=/manifest/@package"]
            return (try? await tools.run(.bundletool, arguments).get())?.text.trimmed
        case .ipa: return await bundleID(ofIPA: artifact.path)
        }
    }

    private static func info(atApp path: String) -> [String: Any]? {
        guard let data = FileManager.default.contents(atPath: "\(path)/Info.plist") else { return nil }
        return (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any]
    }

    private func packageName(ofAPK path: String) async -> String? {
        guard let sdk = settings.settings.path(.androidSDK) else { return nil }
        let versions = (try? FileManager.default.contentsOfDirectory(atPath: "\(sdk)/build-tools")) ?? []
        guard let newest = versions.max(by: { $0.localizedStandardCompare($1) == .orderedAscending }) else { return nil }
        let request = ProcessRequest(
            executable: "\(sdk)/build-tools/\(newest)/aapt2", arguments: ["dump", "packagename", path])
        guard let output = try? await runner.run(request, timeout: .seconds(30)), output.isSuccess else { return nil }
        return output.text.trimmed
    }

    private func bundleID(ofIPA path: String) async -> String? {
        let request = ProcessRequest(
            executable: "/usr/bin/unzip", arguments: ["-p", path, "Payload/*.app/Info.plist"])
        guard let output = try? await runner.run(request, timeout: .seconds(30)), output.isSuccess,
              let info = (try? PropertyListSerialization.propertyList(
                from: output.standardOutput, format: nil)) as? [String: Any]
        else { return nil }
        return info["CFBundleIdentifier"] as? String
    }
}
