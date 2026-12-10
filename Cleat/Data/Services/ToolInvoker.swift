import Foundation

/// A program the app runs. Each is found through a Tool Path, never through `PATH` (FR-3).
enum Tool: Sendable {
    case adb, emulator, avdmanager, flutter, bundletool, xcrun, xcodebuild, java

    var kind: ToolKind {
        switch self {
        case .adb: .adb
        case .emulator: .emulator
        case .avdmanager: .avdmanager
        case .flutter: .flutter
        case .bundletool: .bundletool
        case .xcrun, .xcodebuild: .xcodeDeveloper
        case .java: .jdk
        }
    }

    /// What must exist for the saved path of `kind` to still be good.
    func requiredFile(at path: String) -> String {
        self == .xcrun ? Tool.xcodebuild.executable(at: path) : executable(at: path)
    }

    /// The executable, given the saved path of `kind`.
    func executable(at path: String) -> String {
        switch self {
        // The system shim, which picks the developer directory from `DEVELOPER_DIR`.
        case .xcrun: "/usr/bin/xcrun"
        case .xcodebuild: "\(path)/usr/bin/xcodebuild"
        case .java: "\(path)/bin/java"
        case .adb, .emulator, .avdmanager, .flutter, .bundletool: path
        }
    }
}

@MainActor
protocol ToolInvoking: AnyObject {
    /// A ready-to-spawn request for `tool`, with the tool environment applied.
    func request(_ tool: Tool, _ arguments: [String], in directory: String?) async -> Result<ProcessRequest, ToolError>
    /// Runs `tool` and succeeds only on exit code 0.
    func run(_ tool: Tool, _ arguments: [String], in directory: String?, timeout: Duration?)
        async -> Result<ProcessOutput, ToolError>
}

extension ToolInvoking {
    func run(_ tool: Tool, _ arguments: [String], timeout: Duration? = .seconds(60))
        async -> Result<ProcessOutput, ToolError> {
        await run(tool, arguments, in: nil, timeout: timeout)
    }
}

@MainActor
final class ToolInvoker: ToolInvoking {
    private let settings: SettingsRepository
    private let runner: any ProcessRunning
    private let shell: ShellEnvironmentService
    private let alerts: ToolAlerts
    private let fileSystem: FileSystem

    init(settings: SettingsRepository, runner: any ProcessRunning, shell: ShellEnvironmentService,
         alerts: ToolAlerts, fileSystem: FileSystem = .real) {
        self.settings = settings
        self.runner = runner
        self.shell = shell
        self.alerts = alerts
        self.fileSystem = fileSystem
    }

    func request(_ tool: Tool, _ arguments: [String], in directory: String?) async -> Result<ProcessRequest, ToolError> {
        let current = settings.settings
        guard let path = current.path(tool.kind) else { return .failure(.notConfigured(tool.kind)) }
        let executable = tool.executable(at: path)
        guard fileSystem.isExecutable(tool.requiredFile(at: path)) else {
            alerts.report(tool.kind)
            return .failure(.missing(tool.kind, path: path))
        }
        alerts.resolve(tool.kind)
        let environment = Self.environment(await shell.environment(), settings: current)
        return .success(ProcessRequest(
            executable: executable, arguments: arguments,
            environment: environment, workingDirectory: directory))
    }

    func run(_ tool: Tool, _ arguments: [String], in directory: String?, timeout: Duration?)
        async -> Result<ProcessOutput, ToolError> {
        switch await request(tool, arguments, in: directory) {
        case let .failure(error):
            return .failure(error)
        case let .success(request):
            do {
                let output = try await runner.run(request, timeout: timeout)
                guard output.isSuccess else {
                    return .failure(.failed(message: output.diagnostic, exitCode: output.exitCode))
                }
                return .success(output)
            } catch {
                return .failure(ToolError(error))
            }
        }
    }

    /// Points the tools' own variables at the saved Tool Paths.
    static func environment(_ base: [String: String], settings: AppSettings) -> [String: String] {
        var environment = base
        if let sdk = settings.path(.androidSDK) {
            environment["ANDROID_HOME"] = sdk
            environment["ANDROID_SDK_ROOT"] = sdk
        }
        if let jdk = settings.path(.jdk) { environment["JAVA_HOME"] = jdk }
        if let developer = settings.path(.xcodeDeveloper) { environment["DEVELOPER_DIR"] = developer }
        return environment
    }
}
