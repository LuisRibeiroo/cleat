extension LogLevel {
    /// The level and everything more severe.
    var title: String {
        switch self {
        case .debug: "Debug and up"
        case .info: "Info and up"
        case .warning: "Warnings and errors"
        case .error: "Errors only"
        }
    }
}
