import Foundation

/// All Run Configurations of a Project: from its Stacks, `launch.json` and `tasks.json`.
enum RunConfigurationBuilder {
    /// Offered while variants or schemes are not detected yet.
    private static let fallbackVariant = "debug"
    private static let fallbackConfiguration = "Debug"

    static func configurations(for project: Project, environment: [String: String]) -> [RunConfiguration] {
        let editor = EditorConfig(root: project.path)
        let resolver = VariableResolver(workspace: project.path, environment: environment)
        let tasks = TaskTranslator(file: editor.tasks, resolver: resolver)
        let launch = LaunchTranslator(resolver: resolver, tasks: tasks).configurations(file: editor.launch)
        let derived = project.stacks.flatMap { stack in
            switch stack {
            case .flutter: flutter(project, extraArguments: editor.flutterRunArguments)
            case .android: android(project)
            case .ios: ios(project)
            }
        }
        // `dart.flutterRunAdditionalArgs` applies to every Flutter run, as in the editor.
        return derived + launch.map { adding(editor.flutterRunArguments, to: $0) } + tasks.configurations()
    }

    private static func adding(_ arguments: [String], to configuration: RunConfiguration) -> RunConfiguration {
        guard case var .flutter(launch) = configuration.kind else { return configuration }
        launch.toolArguments = arguments + launch.toolArguments
        var configuration = configuration
        configuration.kind = .flutter(launch)
        return configuration
    }

    /// One per `lib/main*.dart`, times the flavors.
    private static func flutter(_ project: Project, extraArguments: [String]) -> [RunConfiguration] {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: "\(project.path)/lib")) ?? []
        let entries = files.filter { $0.hasPrefix("main") && $0.hasSuffix(".dart") }.sorted()
        let flavors = flavors(of: project)
        return entries.flatMap { file in
            (flavors.isEmpty ? [nil] : flavors.map(Optional.some)).map { flavor in
                var launch = FlutterLaunch(workingDirectory: project.path)
                launch.target = "lib/\(file)"
                launch.flavor = flavor
                launch.toolArguments = extraArguments
                let name = [file.replacingOccurrences(of: ".dart", with: ""), flavor]
                    .compactMap { $0 }.joined(separator: " · ")
                return RunConfiguration(name: name, source: .stack(.flutter), kind: .flutter(launch))
            }
        }
    }

    /// Android variants without their build type, and iOS schemes other than `Runner`.
    static func flavors(of project: Project) -> [String] {
        let variants = project.androidVariants?.values.values.flatMap { $0 } ?? []
        let android = variants.compactMap { variant in
            ["Debug", "Release", "Profile"].lazy
                .filter { variant.hasSuffix($0) && variant.count > $0.count }
                .map { String(variant.dropLast($0.count)) }
                .first
        }
        let ios = project.iosSchemes?.values.schemes.filter { $0 != "Runner" } ?? []
        return Array(Set(android + ios)).sorted()
    }

    private static func android(_ project: Project) -> [RunConfiguration] {
        project.androidModules.flatMap { module in
            let detected = project.androidVariants?.values[module] ?? []
            return (detected.isEmpty ? [fallbackVariant] : detected).map { variant in
                RunConfiguration(
                    name: "\(module) · \(variant)", source: .stack(.android),
                    kind: .android(module: module, variant: variant))
            }
        }
    }

    private static func ios(_ project: Project) -> [RunConfiguration] {
        guard let container = StackDetector.iosContainer(at: project.path),
              let found = project.iosSchemes?.values else { return [] }
        // The first scheme and `Debug` come first, as the default (US-019).
        let configurations = found.configurations.isEmpty
            ? [fallbackConfiguration]
            : found.configurations.sorted { first, _ in first == fallbackConfiguration }
        return found.schemes.flatMap { scheme in
            configurations.map { configuration in
                RunConfiguration(
                    name: "\(scheme) · \(configuration)", source: .stack(.ios),
                    kind: .ios(root: project.path, container: container, scheme: scheme, configuration: configuration))
            }
        }
    }
}
