import Foundation

/// The slow questions about a Project: iOS schemes and Android variants (US-019, US-020).
@MainActor
struct OptionDetectionService {
    private static let failureLines = 20

    let tools: any ToolInvoking

    /// `root` is the folder holding the `.xcworkspace` or `.xcodeproj`.
    func iosSchemes(at root: String) async -> Result<IOSSchemes, ToolError> {
        guard let container = StackDetector.iosContainer(at: root) else {
            return .failure(.launch("No Xcode workspace or project in \(root)."))
        }
        let isWorkspace = container.hasSuffix(".xcworkspace")
        var listed = await list([isWorkspace ? "-workspace" : "-project", container], in: root)
        if isWorkspace { listed = await workspaceDetails(listed, in: root) }
        return listed.map { Self.keepingOwnSchemes($0, at: root) }
    }

    private func workspaceDetails(_ listed: Result<IOSSchemes, ToolError>, in root: String)
        async -> Result<IOSSchemes, ToolError> {
        guard case var .success(found) = listed else { return listed }
        // A workspace lists no configurations, and CocoaPods adds a scheme per pod.
        let projects = ((try? FileManager.default.contentsOfDirectory(atPath: root)) ?? []).sorted()
        if let project = projects.first(where: { $0.hasSuffix(".xcodeproj") }),
           case let .success(own) = await list(["-project", project], in: root) {
            found.configurations = own.configurations
        }
        if projects.contains("Pods"), case let .success(pods) = await list(["-project", "Pods/Pods.xcodeproj"], in: root) {
            found.schemes.removeAll(where: pods.schemes.contains)
        }
        return .success(found)
    }

    /// `-list` also names a scheme per Swift package product. When the project has
    /// scheme files of its own, only those are its schemes.
    static func keepingOwnSchemes(_ found: IOSSchemes, at root: String) -> IOSSchemes {
        let owned = found.schemes.filter(schemeFiles(at: root).contains)
        guard !owned.isEmpty else { return found }
        return IOSSchemes(schemes: owned, configurations: found.configurations)
    }

    private static func schemeFiles(at root: String) -> Set<String> {
        let files = FileManager.default
        let containers = ((try? files.contentsOfDirectory(atPath: root)) ?? [])
            .filter { $0.hasSuffix(".xcodeproj") || $0.hasSuffix(".xcworkspace") }
        let folders = containers.flatMap { container in
            let users = (try? files.contentsOfDirectory(atPath: "\(root)/\(container)/xcuserdata")) ?? []
            return (["xcshareddata"] + users.map { "xcuserdata/\($0)" })
                .map { "\(root)/\(container)/\($0)/xcschemes" }
        }
        let names = folders.flatMap { (try? files.contentsOfDirectory(atPath: $0)) ?? [] }
        return Set(names.filter { $0.hasSuffix(".xcscheme") }.map { String($0.dropLast(".xcscheme".count)) })
    }

    private func list(_ container: [String], in root: String) async -> Result<IOSSchemes, ToolError> {
        let result = await tools.run(
            .xcodebuild, ["-list", "-json"] + container, in: root, timeout: .seconds(180))
        return result.flatMap { output in
            Result { () throws(ToolError) in try Self.parseSchemes(output.text) }
        }
    }

    static func parseSchemes(_ text: String) throws(ToolError) -> IOSSchemes {
        guard let start = text.firstIndex(of: "{"),
              let object = JSONC.object(from: String(text[start...])) as? [String: Any],
              let info = (object["project"] ?? object["workspace"]) as? [String: Any],
              let schemes = info["schemes"] as? [String]
        else { throw .unreadableOutput("xcodebuild -list") }
        return IOSSchemes(schemes: schemes, configurations: info["configurations"] as? [String] ?? [])
    }

    /// `root` is the folder holding `gradlew`.
    func androidVariants(at root: String, module: String) async -> Result<[String], ToolError> {
        let result = await tools.run(
            .gradle(root: root), [":\(module):tasks", "--group", "install", "--console=plain"],
            in: root, timeout: .seconds(600))
        switch result {
        case let .success(output):
            return .success(Self.parseVariants(output.text))
        case let .failure(.failed(message, exitCode)):
            let tail = message.lines.suffix(Self.failureLines).joined(separator: "\n")
            return .failure(.failed(message: tail, exitCode: exitCode))
        case let .failure(error):
            return .failure(error)
        }
    }

    /// Variants from the `install<Variant>` task names, leaving out test APKs.
    static func parseVariants(_ text: String) -> [String] {
        text.lines.compactMap { line in
            guard let match = line.firstMatch(of: /^install([A-Z][A-Za-z0-9]*)(?:\s|$)/) else { return nil }
            let name = String(match.output.1)
            guard !name.hasSuffix("AndroidTest"), !name.hasSuffix("UnitTest"), name != "Dist" else { return nil }
            return name.prefix(1).lowercased() + name.dropFirst()
        }
    }
}
