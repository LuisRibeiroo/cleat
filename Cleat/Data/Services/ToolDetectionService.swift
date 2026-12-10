import Foundation

struct ToolDetection: Equatable, Sendable {
    var path: String
    /// Where the value came from, shown next to it.
    var source: String
}

/// Suggests Tool Paths. It never saves anything (ADR-0004).
struct ToolDetectionService: Sendable {
    private static let studioRuntime = "Android Studio.app/Contents/jbr/Contents/Home"

    var appEnvironment: [String: String]
    var shellEnvironment: @Sendable () async -> [String: String]
    /// Runs a command and returns its trimmed standard output, or `nil` on failure.
    var commandOutput: @Sendable (String, [String]) async -> String?
    var fileSystem = FileSystem.real
    var home = NSHomeDirectory()

    func detect() async -> [ToolKind: ToolDetection] {
        let shell = await shellEnvironment()
        var found: [ToolKind: ToolDetection] = [:]
        found[.androidSDK] = androidSDK(shell: shell)
        if let sdk = found[.androidSDK]?.path {
            found.merge(toolsInside(sdk: sdk)) { _, new in new }
        }
        found[.xcodeDeveloper] = await xcodeDeveloper()
        found[.flutter] = lookup("flutter", in: shell)
        found[.jdk] = await jdk(shell: shell)
        found[.bundletool] = lookup("bundletool", in: shell)
        return found
    }

    /// adb, emulator and avdmanager, for the ones present in `sdk`.
    func toolsInside(sdk: String) -> [ToolKind: ToolDetection] {
        var found: [ToolKind: ToolDetection] = [:]
        for kind in ToolKind.allCases {
            guard let relative = kind.pathInAndroidSDK else { continue }
            let path = "\(sdk)/\(relative)"
            if fileSystem.isExecutable(path) {
                found[kind] = ToolDetection(path: path, source: "Android SDK")
            }
        }
        return found
    }

    private func androidSDK(shell: [String: String]) -> ToolDetection? {
        let keys = ["ANDROID_HOME", "ANDROID_SDK_ROOT"]
        let candidates =
            keys.compactMap { key in appEnvironment[key].map { ToolDetection(path: $0, source: key) } }
            + keys.compactMap { key in shell[key].map { ToolDetection(path: $0, source: "\(key) (login shell)") } }
            + [ToolDetection(path: "\(home)/Library/Android/sdk", source: "Default folder")]
        return candidates.first { fileSystem.isDirectory($0.path) }
    }

    private func xcodeDeveloper() async -> ToolDetection? {
        guard let path = await commandOutput("/usr/bin/xcode-select", ["-p"]),
              fileSystem.isDirectory(path) else { return nil }
        return ToolDetection(path: path, source: "xcode-select -p")
    }

    /// The first match on the login shell's `PATH`. A shim is kept as-is, not resolved.
    private func lookup(_ name: String, in shell: [String: String]) -> ToolDetection? {
        (shell["PATH"] ?? "").split(separator: ":")
            .map { "\($0)/\(name)" }
            .first { fileSystem.exists($0, asFolder: false) }
            .map { ToolDetection(path: $0, source: "Login shell PATH") }
    }

    private func jdk(shell: [String: String]) async -> ToolDetection? {
        var candidates: [ToolDetection] = []
        if let home = appEnvironment["JAVA_HOME"] ?? shell["JAVA_HOME"] {
            candidates.append(ToolDetection(path: home, source: "JAVA_HOME"))
        }
        if let path = await commandOutput("/usr/libexec/java_home", []) {
            candidates.append(ToolDetection(path: path, source: "/usr/libexec/java_home"))
        }
        candidates += ["/Applications", "\(home)/Applications"].map {
            ToolDetection(path: "\($0)/\(Self.studioRuntime)", source: "Android Studio")
        }
        return candidates.first { fileSystem.isExecutable("\($0.path)/bin/java") }
    }
}
