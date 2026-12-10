import Foundation

/// Names and places captured files.
enum CaptureFile {
    /// `<device>-<yyyyMMdd-HHmmss>.<extension>`, without overwriting.
    static func url(in folder: String, device: String, extension suffix: String, date: Date = .now) -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let safe = device.replacing(/[\/:]/, with: "-")
        let base = "\(safe)-\(formatter.string(from: date))"
        let directory = URL(filePath: folder)
        var url = directory.appending(path: "\(base).\(suffix)")
        var copy = 1
        while FileManager.default.fileExists(atPath: url.path) {
            copy += 1
            url = directory.appending(path: "\(base)-\(copy).\(suffix)")
        }
        return url
    }
}

/// A PNG of any booted or connected Device (US-010).
@MainActor
struct ScreenshotService {
    let tools: any ToolInvoking

    func capture(_ device: Device, into folder: String) async -> Result<URL, ToolError> {
        guard let id = device.toolID else { return .failure(.launch("\(device.name) is not running.")) }
        let file = CaptureFile.url(in: folder, device: device.name, extension: "png")
        do {
            try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        } catch {
            return .failure(.launch("Could not create \(folder): \(error.localizedDescription)"))
        }
        let result: Result<Void, ToolError> = switch (device.platform, device.kind) {
        case (.android, _): await android(id, to: file)
        case (.ios, .physical):
            await run(.xcrun, ["devicectl", "device", "capture", "screenshot", "--device", id, "--destination", file.path])
        case (.ios, _): await run(.xcrun, ["simctl", "io", id, "screenshot", file.path])
        }
        return result.map { file }
    }

    private func run(_ tool: Tool, _ arguments: [String]) async -> Result<Void, ToolError> {
        await tools.run(tool, arguments).map { _ in }
    }

    private func android(_ serial: String, to file: URL) async -> Result<Void, ToolError> {
        await tools.run(.adb, ["-s", serial, "exec-out", "screencap", "-p"]).flatMap { output in
            guard !output.standardOutput.isEmpty else { return .failure(.unreadableOutput("screencap")) }
            do {
                try output.standardOutput.write(to: file)
                return .success(())
            } catch {
                return .failure(.launch("Could not save \(file.lastPathComponent): \(error.localizedDescription)"))
            }
        }
    }
}
