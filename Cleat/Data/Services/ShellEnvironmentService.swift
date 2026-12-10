import Foundation

/// The login shell's environment. A GUI app gets launchd's minimal `PATH`, which hides
/// tools such as `flutter` from detection and `pod` or `node` from the tools we start.
/// It never overrides a saved Tool Path (ADR-0004).
actor ShellEnvironmentService {
    private static let marker = "__CLEAT_ENV__"
    private static let timeout: Duration = .seconds(10)

    private let runner: any ProcessRunning
    private let base: [String: String]
    private var capture: Task<[String: String], Never>?

    init(runner: any ProcessRunning, base: [String: String] = ProcessInfo.processInfo.environment) {
        self.runner = runner
        self.base = base
    }

    /// The app's environment overlaid with the login shell's, captured once.
    func environment() async -> [String: String] {
        if let capture { return await capture.value }
        let task = Task { [runner, base] in
            let request = ProcessRequest(
                executable: base["SHELL"] ?? "/bin/zsh",
                arguments: ["-ilc", "echo \(Self.marker); /usr/bin/env -0"],
                environment: base)
            guard let output = try? await runner.run(request, timeout: Self.timeout) else { return base }
            return base.merging(Self.parse(output.text)) { _, shell in shell }
        }
        capture = task
        return await task.value
    }

    /// Reads `env -0` output, skipping whatever the shell printed while starting.
    static func parse(_ text: String) -> [String: String] {
        guard let start = text.range(of: marker + "\n") else { return [:] }
        var environment: [String: String] = [:]
        for entry in text[start.upperBound...].split(separator: "\0") {
            guard let separator = entry.firstIndex(of: "=") else { continue }
            environment[String(entry[..<separator])] = String(entry[entry.index(after: separator)...])
        }
        return environment
    }
}
