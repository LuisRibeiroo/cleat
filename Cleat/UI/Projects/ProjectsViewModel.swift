import AppKit
import Foundation
import Observation

@MainActor
@Observable
final class ProjectsViewModel {
    var selectedID: Project.ID?
    private(set) var addError: String?
    /// By `Project.checkoutKey`: the SDK and the Run Configurations come from the folder it runs from.
    private var sdkCommands: [String: Command<FlutterSDK, ToolError>] = [:]
    private var schemeCommands: [Project.ID: Command<Void, ToolError>] = [:]
    private var variantCommands: [Project.ID: Command<Void, ToolError>] = [:]
    private var loaded: [String: [RunConfiguration]] = [:]
    /// App icons found on disk. A Project without one has no entry.
    private(set) var icons: [Project.ID: NSImage] = [:]
    private var iconsChecked: Set<Project.ID> = []

    private let repository: ProjectRepository
    let worktrees: WorktreeRepository
    private let flutter: FlutterSDKService
    private let detection: OptionDetectionService
    private let environment: @Sendable () async -> [String: String]
    private let iconService: ProjectIconService
    private let customIcons: CustomProjectIconService
    private(set) var iconError: String?

    init(repository: ProjectRepository, flutter: FlutterSDKService, detection: OptionDetectionService,
         icons: ProjectIconService = ProjectIconService(), worktrees: WorktreeRepository = WorktreeRepository(),
         environment: @escaping @Sendable () async -> [String: String]) {
        iconService = icons
        customIcons = CustomProjectIconService(directory: repository.directory.appending(path: "ProjectIcons"))
        self.repository = repository
        self.worktrees = worktrees
        self.flutter = flutter
        self.detection = detection
        self.environment = environment
        selectedID = repository.projects.first?.id
    }

    var projects: [Project] { repository.projects }
    var selected: Project? { selectedID.flatMap(project) }

    /// The Project as it runs now: from the worktree picked, else the folder added.
    func project(_ id: Project.ID) -> Project? {
        repository.project(id).map(worktrees.resolve)
    }
    var errorMessage: String? { addError ?? iconError ?? repository.saveError?.message }

    func add(path: String) {
        switch repository.add(path: path) {
        case let .success(project):
            addError = nil
            selectedID = project.id
            Task {
                await worktrees.refresh(project)
                if let resolved = self.project(project.id) { await detectOptions(resolved, onlyMissing: true) }
            }
        case let .failure(error):
            addError = error.message
        }
    }

    func remove(_ id: Project.ID) {
        if let project = repository.project(id) { customIcons.remove(project) }
        repository.remove(id)
        let ofProject = { (key: String) in key.hasPrefix(id.uuidString) }
        sdkCommands = sdkCommands.filter { !ofProject($0.key) }
        loaded = loaded.filter { !ofProject($0.key) }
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
        guard let project = project(id) else { return }
        sdkCommands[project.checkoutKey] = nil
        await loadIcon(for: project)
        await load(project)
        await detectOptions(project, onlyMissing: false)
    }

    /// The Run Configurations of a Project with the slow detections done, for a caller that cannot
    /// watch the window fill in (the command line). The detections that already ran are kept.
    ///
    /// The detections (Xcode schemes, Gradle variants) can take minutes, so this waits for them only
    /// up to `limit`. They go on in the background and are saved when done. Returns whether they
    /// finished, so the caller can say the list may be incomplete.
    func prepare(_ project: Project, limit: Duration = .seconds(20)) async -> Bool {
        await load(project)
        var finished = false
        Task { [self] in
            await detectOptions(project, onlyMissing: true)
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

    // MARK: Worktrees

    /// Asks git again which worktrees the Project has.
    func refreshWorktrees(_ id: Project.ID) async {
        guard let project = repository.project(id) else { return }
        await worktrees.refresh(project)
    }

    /// Asks it for every Project, side by side, for a caller that must find the worktree a folder is in.
    func refreshAllWorktrees() async {
        let asking = repository.projects.map { project in Task { await worktrees.refresh(project) } }
        for task in asking { await task.value }
    }

    /// The Project run from the worktree at `folder`, or from the folder added when `folder` is `nil`,
    /// after asking git again. `nil` when that worktree is gone.
    func project(_ id: Project.ID, checkout folder: String?) async -> Project? {
        guard let base = repository.project(id) else { return nil }
        await worktrees.refresh(base)
        guard let folder else { return worktrees.project(base, at: base.path) ?? base }
        return worktrees.project(base, at: folder)
    }

    /// What the folder the user added has and this worktree has not (see `WorktreeGaps`).
    func missingFiles(of project: Project) -> [String] {
        project.isLinkedCheckout ? WorktreeGaps.missing(in: project.root, from: project.path) : []
    }

    /// Selects the Project, and the worktree it is run from.
    func show(_ project: Project) {
        selectedID = project.id
        if let checkout = project.checkout { worktrees.pick(checkout, for: project.id) }
    }

    /// Runs the Project from `worktree` from now on, and reads what it holds.
    func pick(_ worktree: Worktree, for id: Project.ID) async {
        worktrees.pick(worktree, for: id)
        await load(id)
    }

    // MARK: Run Configurations

    /// Reads the editor files and the resolved Flutter SDK of a Project.
    func load(_ id: Project.ID) async {
        guard let project = project(id) else { return }
        await load(project)
    }

    func load(_ project: Project) async {
        await refreshConfigurations(project)
        guard project.stacks.contains(.flutter), sdkCommands[project.checkoutKey] == nil else { return }
        let command = Command<FlutterSDK, ToolError> { [flutter] in
            await flutter.sdk(for: project)
        }
        sdkCommands[project.checkoutKey] = command
        await command.execute()
    }

    func configurations(for id: Project.ID) -> [RunConfiguration] {
        project(id).map(configurations) ?? []
    }

    func configurations(for project: Project) -> [RunConfiguration] {
        loaded[project.checkoutKey] ?? []
    }

    /// Those, plus the profile, release and attach of the derived Flutter ones.
    func composableConfigurations(for id: Project.ID) -> [RunConfiguration] {
        configurations(for: id).flatMap(\.composableVariants)
    }

    func composableConfigurations(for project: Project) -> [RunConfiguration] {
        configurations(for: project).flatMap(\.composableVariants)
    }

    func sdk(for id: Project.ID) -> Command<FlutterSDK, ToolError>? {
        project(id).flatMap { sdkCommands[$0.checkoutKey] }
    }

    func schemeDetection(for id: Project.ID) -> Command<Void, ToolError>? {
        schemeCommands[id]
    }

    func variantDetection(for id: Project.ID) -> Command<Void, ToolError>? {
        variantCommands[id]
    }

    /// Builds again from the files of the folder it runs from, with the options detected so far.
    private func refreshConfigurations(_ project: Project) async {
        let environment = await environment()
        guard let current = repository.project(project.id)?.using(project.checkout) else { return }
        loaded[project.checkoutKey] = RunConfigurationBuilder.configurations(for: current, environment: environment)
    }

    /// Runs the slow detections in the background, side by side. They look at the folder the user
    /// added; the worktrees of a repository share its schemes and variants.
    private func detectOptions(_ project: Project, onlyMissing: Bool) async {
        await refreshConfigurations(project)
        async let schemes: Void = detectSchemes(project, onlyMissing: onlyMissing)
        async let variants: Void = detectVariants(project, onlyMissing: onlyMissing)
        _ = await (schemes, variants)
    }

    private func detectSchemes(_ checkout: Project, onlyMissing: Bool) async {
        let id = checkout.id
        guard let project = repository.project(id), !(onlyMissing && project.iosSchemes != nil),
              schemeCommands[id]?.isRunning != true else { return }
        let isFlutter = project.stacks.contains(.flutter)
        guard isFlutter || project.stacks.contains(.ios) else { return }
        let root = isFlutter ? "\(project.path)/ios" : project.path
        guard StackDetector.iosContainer(at: root) != nil else { return }
        let command = Command<Void, ToolError> { [detection, repository, weak self] in
            await detection.iosSchemes(at: root).asyncFlatMap { schemes in
                repository.update(id) { $0.iosSchemes = DetectedOptions(values: schemes, detectedAt: .now) }
                await self?.refreshConfigurations(checkout)
                return .success(())
            }
        }
        schemeCommands[id] = command
        await command.execute()
    }

    private func detectVariants(_ checkout: Project, onlyMissing: Bool) async {
        let id = checkout.id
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
            await self?.refreshConfigurations(checkout)
            return .success(())
        }
        variantCommands[id] = command
        await command.execute()
    }
}
