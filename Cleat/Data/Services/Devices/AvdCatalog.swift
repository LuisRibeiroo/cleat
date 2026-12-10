import Foundation

struct AvdInfo: Equatable, Sendable {
    var displayName: String?
    var apiLevel: String?
}

/// Reads what an AVD says about itself, so Emulators that are not running can be described.
struct AvdCatalog: Sendable {
    var directory: URL

    init(environment: [String: String] = ProcessInfo.processInfo.environment) {
        if let custom = environment["ANDROID_AVD_HOME"] {
            directory = URL(filePath: custom)
        } else {
            directory = URL(filePath: NSHomeDirectory()).appending(path: ".android/avd")
        }
    }

    init(directory: URL) {
        self.directory = directory
    }

    func info(for name: String) -> AvdInfo {
        let config = values(at: directory.appending(path: "\(name).avd/config.ini"))
        let pointer = values(at: directory.appending(path: "\(name).ini"))
        let target = config["target"] ?? pointer["target"]
        return AvdInfo(
            displayName: config["avd.ini.displayname"],
            apiLevel: target.map { $0.replacingOccurrences(of: "android-", with: "") })
    }

    private func values(at url: URL) -> [String: String] {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return [:] }
        return AvdParser.ini(from: text)
    }
}
