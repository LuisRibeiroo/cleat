import Foundation
import Observation

@MainActor
@Observable
final class ProjectsViewModel {
    var selectedID: Project.ID?
    private(set) var addError: String?
    private var sdkCommands: [Project.ID: Command<FlutterSDK, ToolError>] = [:]
    private var schemeCommands: [Project.ID: Command<Void, ToolError>] = [:]
    private var variantCommands: [Project.ID: Command<Void, ToolError>] = [:]
    private var loaded: [Project.ID: [RunConfiguration]] = [:]

    private let repository: ProjectRepository
    private let flutter: FlutterSDKService
    private let detection: OptionDetectionService
    private let environment: @Sendable () async -> [String: String]

    init(repository: ProjectRepository, flutter: FlutterSDKService, detection: OptionDetectionService,
         environment: @escaping @Sendable () async -> [String: String]) {
        self.repository = repository
        self.flutter = flutter
        self.detection = detection
        self.environment = environment
        selectedID = repository.projects.first?.id
    }

    var projects: [Project] { repository.projects }
    var selected: Project? { selectedID.flatMap(repository.project) }
    var errorMessage: String? { addError ?? repository.saveError?.message }

    func add(path: String) {
        switch repository.add(path: path) {
        case let .success(project):
            addError = nil
            selectedID = project.id
            Task { await detectOptions(project.id, onlyMissing: true) }
        case let .failure(error):
            addError = error.message
        }
    }

    func remove(_ id: Project.ID) {
        repository.remove(id)
        sdkCommands[id] = nil
        loaded[id] = nil
        if selectedID == id { selectedID = repository.projects.first?.id }
    }

    func redetect(_ id: Project.ID) async {
        repository.redetectStacks(id)
        sdkCommands[id] = nil
        await load(id)
        await detectOptions(id, onlyMissing: false)
    }

    /// Reads the editor files and the resolved Flutter SDK of a Project.
    func load(_ id: Project.ID) async {
        await refreshConfigurations(id)
        guard let project = repository.project(id), project.stacks.contains(.flutter),
              sdkCommands[id] == nil else { return }
        let command = Command<FlutterSDK, ToolError> { [flutter] in
            await flutter.sdk(forProjectAt: project.path)
        }
        sdkCommands[id] = command
        await command.execute()
    }

    func configurations(for id: Project.ID) -> [RunConfiguration] {
        loaded[id] ?? []
    }

    func sdk(for id: Project.ID) -> Command<FlutterSDK, ToolError>? {
        sdkCommands[id]
    }

    func schemeDetection(for id: Project.ID) -> Command<Void, ToolError>? {
        schemeCommands[id]
    }

    func variantDetection(for id: Project.ID) -> Command<Void, ToolError>? {
        variantCommands[id]
    }

    private func refreshConfigurations(_ id: Project.ID) async {
        let environment = await environment()
        guard let project = repository.project(id) else { return }
        loaded[id] = RunConfigurationBuilder.configurations(for: project, environment: environment)
    }

    /// Runs the slow detections in the background, side by side.
    private func detectOptions(_ id: Project.ID, onlyMissing: Bool) async {
        await refreshConfigurations(id)
        async let schemes: Void = detectSchemes(id, onlyMissing: onlyMissing)
        async let variants: Void = detectVariants(id, onlyMissing: onlyMissing)
        _ = await (schemes, variants)
    }

    private func detectSchemes(_ id: Project.ID, onlyMissing: Bool) async {
        guard let project = repository.project(id), !(onlyMissing && project.iosSchemes != nil) else { return }
        let isFlutter = project.stacks.contains(.flutter)
        guard isFlutter || project.stacks.contains(.ios) else { return }
        let root = isFlutter ? "\(project.path)/ios" : project.path
        guard StackDetector.iosContainer(at: root) != nil else { return }
        let command = Command<Void, ToolError> { [detection, repository, weak self] in
            await detection.iosSchemes(at: root).asyncFlatMap { schemes in
                repository.update(id) { $0.iosSchemes = DetectedOptions(values: schemes, detectedAt: .now) }
                await self?.refreshConfigurations(id)
                return .success(())
            }
        }
        schemeCommands[id] = command
        await command.execute()
    }

    private func detectVariants(_ id: Project.ID, onlyMissing: Bool) async {
        guard let project = repository.project(id), !(onlyMissing && project.androidVariants != nil),
              !project.androidModules.isEmpty else { return }
        let root = project.stacks.contains(.flutter) ? "\(project.path)/android" : project.path
        let command = Command<Void, ToolError> { [detection, repository, weak self] in
            var found: [String: [String]] = [:]
            for module in project.androidModules {
                switch await detection.androidVariants(at: root, module: module) {
                case let .success(variants): found[module] = variants
                case let .failure(error): return .failure(error)
                }
            }
            repository.update(id) { $0.androidVariants = DetectedOptions(values: found, detectedAt: .now) }
            await self?.refreshConfigurations(id)
            return .success(())
        }
        variantCommands[id] = command
        await command.execute()
    }
}
