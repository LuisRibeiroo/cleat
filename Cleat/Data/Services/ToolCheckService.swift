import Foundation

/// Proves a Tool Path works by asking the tool for its version (US-002).
struct ToolCheckService: Sendable {
    private static let timeout: Duration = .seconds(60)

    var runner: any ProcessRunning
    var shellEnvironment: @Sendable () async -> [String: String]
    var fileSystem = FileSystem.real

    func check(_ kind: ToolKind, settings: AppSettings) async -> Result<String, ToolError> {
        guard let path = settings.path(kind) else { return .failure(.notConfigured(kind)) }
        guard fileSystem.exists(path, asFolder: kind.isFolder) else {
            return .failure(.missing(kind, path: path))
        }
        guard let (executable, arguments) = Self.probe(kind, path: path) else {
            return checkSDK(path)
        }
        let environment = await ToolInvoker.environment(shellEnvironment(), settings: settings)
        let request = ProcessRequest(executable: executable, arguments: arguments, environment: environment)
        do {
            let output = try await runner.run(request, timeout: Self.timeout)
            guard output.isSuccess else {
                return .failure(.failed(message: output.diagnostic, exitCode: output.exitCode))
            }
            // `avdmanager` has no version command; its output is the AVD list.
            if kind == .avdmanager { return .success("Works") }
            // `java -version` writes to stderr.
            return .success(output.text.firstNonEmptyLine ?? output.errorText.firstNonEmptyLine ?? "Works")
        } catch {
            return .failure(ToolError(error))
        }
    }

    /// The version command, or `nil` for a folder with nothing to run.
    static func probe(_ kind: ToolKind, path: String) -> (String, [String])? {
        switch kind {
        case .androidSDK: nil
        case .adb: (path, ["version"])
        case .emulator: (path, ["-version"])
        case .avdmanager: (path, ["list", "avd", "-c"])
        case .xcodeDeveloper: ("\(path)/usr/bin/xcodebuild", ["-version"])
        case .flutter: (path, ["--version"])
        case .jdk: ("\(path)/bin/java", ["-version"])
        case .bundletool: (path, ["version"])
        }
    }

    private func checkSDK(_ path: String) -> Result<String, ToolError> {
        let parts = ["platform-tools", "emulator", "cmdline-tools"].filter {
            fileSystem.isDirectory("\(path)/\($0)")
        }
        guard !parts.isEmpty else {
            return .failure(.failed(message: "No Android SDK components in this folder.", exitCode: 1))
        }
        return .success("Contains \(parts.joined(separator: ", "))")
    }
}
