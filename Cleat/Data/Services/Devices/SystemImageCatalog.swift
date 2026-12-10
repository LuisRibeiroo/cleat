import Foundation

/// Lists the system images installed in the SDK that this Mac can run.
enum SystemImageCatalog {
    #if arch(arm64)
    static let hostABI = "arm64-v8a"
    #else
    static let hostABI = "x86_64"
    #endif

    /// Reads `<sdk>/system-images/<api>/<tag>/<abi>`, newest API first.
    static func images(inSDK sdk: String, abi: String = hostABI) -> [SystemImage] {
        let root = URL(filePath: sdk).appending(path: "system-images")
        return folders(in: root).flatMap { api in
            folders(in: root.appending(path: api)).compactMap { tag in
                folders(in: root.appending(path: "\(api)/\(tag)")).contains(abi)
                    ? SystemImage(api: api, tag: tag, abi: abi) : nil
            }
        }
        .sorted { $0.id.compare($1.id, options: .numeric) == .orderedDescending }
    }

    private static func folders(in url: URL) -> [String] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? []
        return names.filter { !$0.hasPrefix(".") }
    }
}
