import Foundation
import Observation

/// The Projects the user added. Cleat never scans for others (FR-11).
@MainActor
@Observable
final class ProjectRepository {
    private(set) var projects: [Project]
    private(set) var saveError: StoreError?
    private let store: JSONStore<[Project]>
    let directory: URL

    init(directory: URL) {
        self.directory = directory
        store = JSONStore(directory: directory, name: "projects")
        do {
            projects = try store.load() ?? []
        } catch {
            projects = []
            saveError = error
        }
    }

    func project(_ id: Project.ID) -> Project? {
        projects.first { $0.id == id }
    }

    /// Adds the folder, or returns the Project already there.
    @discardableResult
    func add(path: String) -> Result<Project, StoreError> {
        let path = URL(filePath: path).standardizedFileURL.path(percentEncoded: false).trimmingSuffix("/")
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory), isDirectory.boolValue else {
            return .failure(StoreError(message: "\(path) is not a folder."))
        }
        if let existing = projects.first(where: { $0.path == path }) { return .success(existing) }
        let project = Self.detected(Project(path: path))
        projects.append(project)
        save()
        return .success(project)
    }

    /// Removes it from the list only; nothing on disk changes.
    func remove(_ id: Project.ID) {
        projects.removeAll { $0.id == id }
        save()
    }

    /// Keeps the order the user dragged the list into.
    func move(at offsets: IndexSet, to destination: Int) {
        projects.moveElements(at: offsets, to: destination)
        save()
    }

    func redetectStacks(_ id: Project.ID) {
        update(id) { $0 = Self.detected($0) }
    }

    func update(_ id: Project.ID, _ change: (inout Project) -> Void) {
        guard let index = projects.firstIndex(where: { $0.id == id }) else { return }
        change(&projects[index])
        save()
    }

    private static func detected(_ project: Project) -> Project {
        var project = project
        let result = StackDetector.detect(at: project.path)
        project.stacks = result.stacks
        project.androidModules = result.androidModules
        return project
    }

    private func save() {
        do {
            try store.save(projects)
            saveError = nil
        } catch {
            saveError = error
        }
    }
}
