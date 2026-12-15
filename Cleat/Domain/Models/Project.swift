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

    var name: String { (path as NSString).lastPathComponent }
}
