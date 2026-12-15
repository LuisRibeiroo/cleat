import Foundation

/// One line of `cleat doctor`: what was checked, whether it holds, and the way out if not.
struct DoctorCheck: Equatable, Sendable {
    var name: String
    var ok: Bool
    /// The current Project needs it. A failed check that is not required is only worth knowing.
    var isRequired: Bool
    var detail: String
    /// What to run to put it right, when the agent can do it.
    var fix: String?
    /// Set when only the user can put it right.
    var handoff: AgentHandoff?
}

enum DoctorChecks {
    /// The Tool Paths a Project's Stacks need to run.
    static func requiredTools(for project: Project?) -> Set<ToolKind> {
        guard let project else { return [] }
        var tools = Set<ToolKind>()
        if project.stacks.contains(.flutter) { tools.insert(.flutter) }
        if project.stacks.contains(.android) { tools.formUnion([.androidSDK, .adb, .jdk]) }
        if project.stacks.contains(.ios) || project.stacks.contains(.flutter) { tools.insert(.xcodeDeveloper) }
        return tools
    }

    /// One check per Tool Path: set, and still there on disk.
    static func tools(_ settings: AppSettings, project: Project?, exists: (String) -> Bool) -> [DoctorCheck] {
        let required = requiredTools(for: project)
        return ToolKind.allCases.map { kind in
            let path = settings.path(kind)
            let isThere = path.map(exists) ?? false
            let detail = if let path { isThere ? path : "\(path) is not there any more" } else { "not set: \(kind.disabledFeatures)" }
            return DoctorCheck(
                name: kind.title, ok: isThere, isRequired: required.contains(kind), detail: detail, fix: nil,
                handoff: isThere ? nil : toolHandoff(kind, detail: detail))
        }
    }

    static func toolHandoff(_ kind: ToolKind, detail: String) -> AgentHandoff {
        AgentHandoff(
            where: "Cleat › Settings › Tool Paths", why: "\(kind.title) \(detail)", then: "cleat doctor",
            open: "cleat open settings")
    }

    /// The first failed check that the Project needs, if any: what the user has to fix.
    static func firstHandoff(_ checks: [DoctorCheck]) -> AgentHandoff? {
        checks.first { !$0.ok && $0.isRequired }?.handoff
    }
}
