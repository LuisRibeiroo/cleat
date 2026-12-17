import AppKit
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
    /// App icons found on disk. A Project without one has no entry.
    private(set) var icons: [Project.ID: NSImage] = [:]
    private var iconsChecked: Set<Project.ID> = []

    private let repository: ProjectRepository
    private let flutter: FlutterSDKService
    private let detection: OptionDetectionService
    private let environment: @Sendable () async -> [String: String]
    private let iconService: ProjectIconService
    private let customIcons: CustomProjectIconService
    private(set) var iconError: String?

    init(repository: ProjectRepository, flutter: FlutterSDKService, detection: OptionDetectionService,
         icons: ProjectIconService = ProjectIconService(),
         environment: @escaping @Sendable () async -> [String: String]) {
        iconService = icons
        customIcons = CustomProjectIconService(directory: repository.directory.appending(path: "ProjectIcons"))
        self.repository = repository
        self.flutter = flutter
        self.detection = detection
        self.environment = environment
        selectedID = repository.projects.first?.id
    }

    var projects: [Project] { repository.projects }
    var selected: Project? { selectedID.flatMap(repository.project) }
    var errorMessage: String? { addError ?? iconError ?? repository.saveError?.message }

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
        if let project = repository.project(id) { customIcons.remove(project) }
        repository.remove(id)
        sdkCommands[id] = nil
        loaded[id] = nil
        icons[id] = nil
        iconsChecked.remove(id)
        if selectedID == id { selectedID = repository.projects.first?.id }
    }

    func move(at offsets: IndexSet, to destination: Int) {
        repository.move(at: offsets, to: destination)
    }

    /// Looks for the Project's app icon once; `redetect` looks again.
    func loadIcon(for project: Project) async {
        guard !iconsChecked.contains(project.id) else { return }
        iconsChecked.insert(project.id)
        let service = iconService, custom = customIcons
        let url = await Task.detached { custom.url(for: project) ?? service.iconURL(for: project) }.value
        icons[project.id] = url.flatMap { NSImage(contentsOf: $0) }
    }

    /// Makes the image the Project's app icon, in place of the detected one.
    func setIcon(from source: URL, for id: Project.ID) {
        guard repository.project(id) != nil else { return }
        do {
            let name = try customIcons.save(source, for: id)
            repository.update(id) { $0.customIcon = name }
            icons[id] = repository.project(id).flatMap { customIcons.url(for: $0) }.flatMap { NSImage(contentsOf: $0) }
            iconError = nil
        } catch {
            iconError = error.localizedDescription
        }
    }

    /// Drops the chosen icon, so the one found in the Project shows again.
    func useDetectedIcon(for id: Project.ID) async {
        guard let project = repository.project(id) else { return }
        customIcons.remove(project)
        repository.update(id) { $0.customIcon = nil }
        iconError = nil
        iconsChecked.remove(id)
        if let updated = repository.project(id) { await loadIcon(for: updated) }
    }

    func redetect(_ id: Project.ID) async {
        iconsChecked.remove(id)
        repository.redetectStacks(id)
        sdkCommands[id] = nil
        if let project = repository.project(id) { await loadIcon(for: project) }
        await load(id)
        await detectOptions(id, onlyMissing: false)
    }

    /// The Run Configurations of a Project with the slow detections done, for a caller that cannot
    /// watch the window fill in (the command line). The detections that already ran are kept.
    ///
    /// The detections (Xcode schemes, Gradle variants) can take minutes, so this waits for them only
    /// up to `limit`. They go on in the background and are saved when done. Returns whether they
    /// finished, so the caller can say the list may be incomplete.
    func prepare(_ id: Project.ID, limit: Duration = .seconds(20)) async -> Bool {
        await load(id)
        var finished = false
        Task { [self] in
            await detectOptions(id, onlyMissing: true)
            finished = true
        }
        let deadline = ContinuousClock.now + limit
        while !finished, ContinuousClock.now < deadline { try? await Task.sleep(for: .milliseconds(100)) }
        return finished
    }

    /// Why a detection of the Project's options failed, such as a Tool Path that is not set.
    func detectionProblems(for id: Project.ID) -> [String] {
        [schemeCommands[id]?.error?.localizedDescription, variantCommands[id]?.error?.localizedDescription].compactMap { $0 }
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

    /// Those, plus the profile and release of the derived Flutter ones.
    func composableConfigurations(for id: Project.ID) -> [RunConfiguration] {
        configurations(for: id).flatMap(\.modeVariants)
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
        guard let project = repository.project(id), !(onlyMissing && project.iosSchemes != nil),
              schemeCommands[id]?.isRunning != true else { return }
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
              !project.androidModules.isEmpty, variantCommands[id]?.isRunning != true else { return }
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
