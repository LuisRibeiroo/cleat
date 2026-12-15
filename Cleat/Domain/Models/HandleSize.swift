/// How large the floating Cleat is drawn.
enum HandleSize: String, Codable, CaseIterable, Identifiable, Sendable {
    case small, medium, large

    var id: Self { self }

    var title: String {
        switch self {
        case .small: "Small"
        case .medium: "Medium"
        case .large: "Large"
        }
    }

    /// Against the large size, which is the reference.
    var scale: Double {
        switch self {
        case .small: 0.6
        case .medium: 0.8
        case .large: 1
        }
    }
}
