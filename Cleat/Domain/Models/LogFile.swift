import Foundation

/// A Log Stream saved on disk (see CONTEXT.md).
struct LogFile: Identifiable, Hashable, Sendable {
    var url: URL
    /// The Project or Device it came from.
    var group: String
    var isDevice: Bool
    var size: Int
    var modifiedAt: Date

    var id: URL { url }
}
