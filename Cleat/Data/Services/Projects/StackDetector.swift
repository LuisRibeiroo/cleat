import Foundation

/// Recognizes the Stacks of a Project from the files at its root (US-016).
enum StackDetector {
    struct Result: Equatable {
        var stacks: [Stack] = []
        var androidModules: [String] = []
    }

    static func detect(at path: String) -> Result {
        // A Flutter Project's own android/ and ios/ folders are part of that one Stack.
        if isFlutter(path) {
            return Result(stacks: [.flutter], androidModules: applicationModules(at: "\(path)/android"))
        }
        var result = Result()
        result.androidModules = applicationModules(at: path)
        if !result.androidModules.isEmpty { result.stacks.append(.android) }
        if iosContainer(at: path) != nil { result.stacks.append(.ios) }
        return result
    }

    static func isFlutter(_ path: String) -> Bool {
        guard let pubspec = text("\(path)/pubspec.yaml") else { return false }
        return pubspec.contains(/(?m)^\s+sdk:\s*flutter\b/)
    }

    /// The workspace to build, else the project, else nil. Names are relative to `path`.
    static func iosContainer(at path: String) -> String? {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: path))?.sorted() ?? []
        return names.first { $0.hasSuffix(".xcworkspace") } ?? names.first { $0.hasSuffix(".xcodeproj") }
    }

    /// Modules that apply the Android application plugin, as Gradle paths without the
    /// leading colon.
    static func applicationModules(at path: String) -> [String] {
        guard let settings = text("\(path)/settings.gradle") ?? text("\(path)/settings.gradle.kts") else { return [] }
        return includedModules(in: settings).filter { module in
            let folder = "\(path)/\(module.replacingOccurrences(of: ":", with: "/"))"
            guard let build = text("\(folder)/build.gradle") ?? text("\(folder)/build.gradle.kts") else { return false }
            return isApplication(build)
        }
    }

    static func includedModules(in settings: String) -> [String] {
        let code = settings.lines.map(\.trimmed).filter { !$0.hasPrefix("//") }.joined(separator: "\n")
        // `include ':app', ':lib'` or `include(":app")`, possibly over several lines.
        let statements = code.matches(of: /\binclude\b\s*\(?((?:\s*["'][^"']+["']\s*,?)+)\s*\)?/)
        return statements.flatMap { statement in
            statement.output.1.matches(of: /["']([^"']+)["']/).map { match in
                String(match.output.1.trimmingPrefix(":"))
            }
        }
    }

    private static func isApplication(_ build: String) -> Bool {
        build.contains("com.android.application") || build.contains(/plugins\.android\.application\b/)
    }

    private static func text(_ path: String) -> String? {
        try? String(contentsOfFile: path, encoding: .utf8)
    }
}
