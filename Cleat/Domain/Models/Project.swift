import Foundation

/// The kind of app a Project holds (see CONTEXT.md).
enum Stack: String, Codable, CaseIterable, Sendable {
    case flutter, android, ios
}

/// Cached results of the slow detections of one Stack (FR-13).
struct DetectedOptions<Value: Codable & Hashable & Sendable>: Codable, Hashable, Sendable {
    var values: Value
    var detectedAt: Date
}

struct IOSSchemes: Codable, Hashable, Sendable {
    var schemes: [String]
    var configurations: [String]
}

/// A folder the user added so its apps can be run (see CONTEXT.md).
struct Project: Identifiable, Codable, Hashable, Sendable {
    var id = UUID()
    var path: String
    var stacks: [Stack] = []
    /// Android application modules, e.g. `app`.
    var androidModules: [String] = []
    /// Android variants by module, e.g. `devDebug`.
    var androidVariants: DetectedOptions<[String: [String]]>?
    var iosSchemes: DetectedOptions<IOSSchemes>?
    /// File name of the app icon the user chose, kept by Cleat. It wins over the detected one.
    var customIcon: String?

    /// The Worktree whose folder is used instead of `path`, set while the Project has more than one.
    /// It lives only in memory: the Project saved is always the folder the user added.
    var checkout: Worktree?

    private enum CodingKeys: String, CodingKey {
        case id, path, stacks, androidModules, androidVariants, iosSchemes, customIcon
    }

    var name: String { (path as NSString).lastPathComponent }

    /// The folder to run from, to read the editor files from, and to start tools in.
    var root: String { checkout?.path ?? path }

    /// Run from a Worktree other than the folder the user added.
    var isLinkedCheckout: Bool { root != path }

    /// Tells the checkouts of one Project apart in what is remembered per Project. The folder the
    /// user added keeps the key it always had.
    var checkoutKey: String { isLinkedCheckout ? "\(id)@\(root)" : "\(id)" }

    /// The branch to show beside the name, when it comes from a Worktree.
    var branchName: String? { checkout?.name }

    /// The folder of the worktree, when it is not the folder the user added.
    var linkedPath: String? { isLinkedCheckout ? root : nil }

    /// What a Run of `configuration` is called: the Project, the recipe, and the branch when it is known.
    func title(running configuration: RunConfiguration) -> String {
        [name, configuration.name, branchName].compactMap { $0 }.joined(separator: " · ")
    }

    /// This Project run from `worktree`, given as its folder for this Project (see `Worktree.runnable`).
    func using(_ worktree: Worktree?) -> Project {
        var project = self
        guard var worktree else {
            project.checkout = nil
            return project
        }
        if Worktree.normalized(worktree.path) == Worktree.normalized(path) { worktree.path = path }
        project.checkout = worktree
        return project
    }
}
